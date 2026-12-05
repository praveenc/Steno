import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: long notes were cut off silently. The Anthropic Messages and
// Bedrock providers hard-coded `max_tokens` to 8192 and never read the
// response's `stop_reason`, so a note that hit the limit was written as if
// complete. The limit is now the persisted `maxOutputTokens` setting, and a
// `max_tokens` stop reason marks the written note as cut off in the status
// and the summarization log.

private struct FixedCredentials: AWSCredentialProviding {
    func resolve() async throws -> AWSCredentials {
        AWSCredentials(accessKeyId: "AKIDTEST", secretAccessKey: "secrettest", sessionToken: nil)
    }
}

private final class SentBox: @unchecked Sendable {
    var sent = Data()
}

/// The provider the app wires for `settings`, with Bedrock's credentials and
/// kiro-cli's subprocess swapped for fakes so nothing real is touched.
private func wiredProvider(
    _ settings: SummarizationSettings,
    transport: HTTPTransport,
    kiroBox: SentBox = SentBox()
) -> SummarizationProvider {
    let provider = SummarizationCoordinator.defaultProviderFactory(settings: settings, token: "k", transport: transport)
    switch provider {
    case let bedrock as BedrockRuntimeProvider:
        return BedrockRuntimeProvider(
            endpointBaseURL: bedrock.endpointBaseURL,
            model: bedrock.model,
            transport: transport,
            credentials: FixedCredentials(),
            maxTokens: bedrock.maxTokens
        )
    case let kiro as KiroCLIProvider:
        return KiroCLIProvider(
            model: kiro.model,
            binaryPath: "/opt/kiro-cli",
            extraArguments: kiro.extraArguments,
            isExecutable: { _ in true },
            runProcess: { _, args, input in
                kiroBox.sent = Data(args.joined(separator: "\u{0}").utf8) + (input ?? Data())
                return Data(sampleSummaryJSON.utf8)
            }
        )
    default:
        return provider
    }
}

private func randomRequest(_ rng: inout SplitMix64) -> SummarizationRequest {
    SummarizationRequest(
        transcript: "Speaker \(rng.next() % 1000): line \(rng.next())",
        title: "Meeting \(rng.next() % 100)",
        platform: ["Zoom", "Slack", "Teams"].randomElement(using: &rng)!,
        date: Date(timeIntervalSince1970: Double(rng.next() % 2_000_000_000))
    )
}

/// An in-range, on-step token limit.
private func randomLimit(_ rng: inout SplitMix64) -> Int {
    let steps = SummarizationSettings.maxMaxOutputTokens / SummarizationSettings.maxOutputTokensStep
    return Int(1 + rng.next() % UInt64(steps)) * SummarizationSettings.maxOutputTokensStep
}

@Suite("Maximum output tokens")
@MainActor
struct MaxOutputTokensPropertyTests {
    @Test("The setting clamps into range on its steps and round-trips through the file")
    func clampsAndRoundTrips() throws {
        let lo = SummarizationSettings.minMaxOutputTokens
        let hi = SummarizationSettings.maxMaxOutputTokens
        let step = SummarizationSettings.maxOutputTokensStep
        #expect(SummarizationSettings.defaults.maxOutputTokens == 10240)
        for seed in UInt64(1)...200 {
            var rng = SplitMix64(seed: seed)
            let raw = Int(Int64(bitPattern: rng.next() % 400_000)) - 100_000
            let clamped = SummarizationSettings.clampMaxOutputTokens(raw)
            #expect((lo...hi).contains(clamped), "seed \(seed): \(raw) clamped to \(clamped)")
            #expect(clamped % step == 0, "seed \(seed): \(clamped) is off step")
            #expect(SummarizationSettings.clampMaxOutputTokens(clamped) == clamped, "seed \(seed): clamp not idempotent")

            var settings = SummarizationSettings.defaults
            settings.maxOutputTokens = randomLimit(&rng)
            let decoded = try JSONDecoder().decode(SummarizationSettings.self, from: settings.encoded())
            #expect(decoded == settings, "seed \(seed): \(settings.maxOutputTokens) did not round-trip")

            // An out-of-range value on disk is clamped on decode and written
            // back on load, so the file says what Steno uses.
            let url = summTempDir().appendingPathComponent("summarization-settings.json")
            defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
            var object = try #require(JSONSerialization.jsonObject(with: settings.encoded()) as? [String: Any])
            object["maxOutputTokens"] = raw
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONSerialization.data(withJSONObject: object).write(to: url)
            let model = SummarizationSettingsModel(settingsURL: url, secrets: FakeSecrets(), environment: [:])
            #expect(model.maxOutputTokens == clamped, "seed \(seed): loaded \(model.maxOutputTokens), want \(clamped)")
            #expect(SummarizationSettings.load(from: url).maxOutputTokens == clamped)
            let onDisk = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            #expect(onDisk["maxOutputTokens"] as? Int == clamped, "seed \(seed): file not written back")
        }

        // A file from before the setting existed yields the default.
        var object = try #require(JSONSerialization.jsonObject(with: SummarizationSettings.defaults.encoded()) as? [String: Any])
        object["maxOutputTokens"] = nil
        let old = try JSONDecoder().decode(SummarizationSettings.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.maxOutputTokens == SummarizationSettings.defaultMaxOutputTokens)
    }

    @Test("Stepping the setting persists it and confirms the save")
    func stepperPersists() throws {
        let url = summTempDir().appendingPathComponent("summarization-settings.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let model = SummarizationSettingsModel(settingsURL: url, secrets: FakeSecrets(), environment: [:])
        var saves = 0
        model.onSaved = { _ in saves += 1 }
        model.maxOutputTokens += SummarizationSettings.maxOutputTokensStep
        #expect(saves == 1)
        #expect(SummarizationSettings.load(from: url).maxOutputTokens == 11264)
        model.maxOutputTokens = 11264
        #expect(saves == 1, "an unchanged value must not report a save")
    }

    @Test("Each sending provider's request carries the configured limit, and only those")
    func requestCarriesLimit() async throws {
        for seed in UInt64(1)...20 {
            var rng = SplitMix64(seed: seed)
            let request = randomRequest(&rng)
            let a = randomLimit(&rng)
            var b = randomLimit(&rng)
            if b == a { b = a == 1024 ? 2048 : a - 1024 }
            for family in ProviderFamily.allCases {
                var bodies: [Data] = []
                for limit in [a, b] {
                    var settings = SummarizationSettings.defaults
                    settings.providerFamily = family
                    settings.maxOutputTokens = limit
                    let transport = FakeTransport(json: "{}")
                    let box = SentBox()
                    _ = try? await wiredProvider(settings, transport: transport, kiroBox: box).summarize(request)
                    let body = transport.lastRequest?.httpBody ?? box.sent
                    bodies.append(body)
                    if family.sendsMaxOutputTokens {
                        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
                        #expect(json["max_tokens"] as? Int == limit, "seed \(seed): \(family) sent \(json["max_tokens"] ?? "nil"), want \(limit)")
                    }
                }
                let canonical = bodies.map { body in
                    (try? JSONSerialization.jsonObject(with: body))
                        .flatMap { try? JSONSerialization.data(withJSONObject: $0, options: .sortedKeys) } ?? body
                }
                let carries = canonical[0] != canonical[1]
                #expect(
                    family.sendsMaxOutputTokens == carries,
                    "seed \(seed): \(family) row shown \(family.sendsMaxOutputTokens), request carries limit \(carries)"
                )
            }
        }
    }

    @Test("A max_tokens stop reason marks the written note cut off; any other does not")
    func stopReasonMarksCutOff() async throws {
        let reasons: [String?] = ["max_tokens", "end_turn", "stop_sequence", "tool_use", "refusal", nil]
        for seed in UInt64(1)...24 {
            var rng = SplitMix64(seed: seed)
            let family: ProviderFamily = rng.next() % 2 == 0 ? .anthropicMessages : .bedrockRuntimeSigV4
            let reason = reasons.randomElement(using: &rng)!
            let limit = randomLimit(&rng)
            var settings = SummarizationSettings.defaults
            settings.providerFamily = family
            settings.keyReference = family == .anthropicMessages ? .environment("K") : .awsProfile("p")
            settings.maxOutputTokens = limit

            var envelope: [String: Any] = ["content": [["type": "text", "text": "# Sync\n\nBody \(rng.next())"]]]
            if let reason { envelope["stop_reason"] = reason }
            let json = try String(decoding: JSONSerialization.data(withJSONObject: envelope), as: UTF8.self)
            let transport = FakeTransport(json: json)

            let dir = summTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let transcript = dir.appendingPathComponent("Zoom_m1_2026-07-18_10-00-00.txt")
            try String(repeating: "Alice: a line of meeting dialogue. ", count: 20).write(to: transcript, atomically: true, encoding: .utf8)
            let logs = dir.appendingPathComponent("logs", isDirectory: true)
            let coordinator = SummarizationCoordinator(
                settingsProvider: { settings },
                keyResolver: KeyResolver(environment: ["K": "sk"], secrets: FakeSecrets()),
                transport: transport,
                notesDirectory: { _ in dir.appendingPathComponent("notes", isDirectory: true) },
                logsDirectory: { logs },
                providerFactory: { s, _, t in wiredProvider(s, transport: t) }
            )
            await coordinator.summarize(url: transcript, context: MeetingContext(title: "Sync", platform: "Zoom", date: Date()))

            let cutOff = reason == "max_tokens"
            guard case .done(let note, let tokens) = coordinator.status else {
                Issue.record("seed \(seed): expected done, got \(coordinator.status)")
                continue
            }
            #expect(FileManager.default.fileExists(atPath: note.path), "seed \(seed): note not written")
            #expect(tokens == (cutOff ? limit : nil), "seed \(seed): \(family) stop \(reason ?? "nil") gave cutOffAt \(tokens.map(String.init) ?? "nil")")

            let line = try String(contentsOf: logs.appendingPathComponent(SummarizationLog.fileName), encoding: .utf8)
                .split(separator: "\n").last.map(String.init) ?? ""
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let entry = try decoder.decode(SummarizationLogEntry.self, from: Data(line.utf8))
            #expect(entry.outcome == "done")
            let want = cutOff
                ? "Note was cut off at \(limit.formatted()) tokens; raise Maximum note length in Settings"
                : nil
            #expect(entry.detail == want, "seed \(seed): log detail \(entry.detail ?? "nil")")
        }
    }
}
