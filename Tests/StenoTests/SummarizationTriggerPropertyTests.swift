import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: three trigger bugs. Backfill guarded only enablement, so Manual
// mode still summarized every saved transcript at launch. A Summarize press in
// Off mode returned from the pipeline with no status and no log, so nothing
// said why it did nothing. And backfill ran from the main window's `.task`, so
// every reopen from the menu bar ran it again (each reopen appended 12 "too
// short" skip lines to the summarization log).

@MainActor
@Suite("Summarization triggers (properties)")
struct SummarizationTriggerPropertyTests {
    static let seeds: [UInt64] = Array(1...40)
    static let long = String(repeating: "Alice: this is a line of meeting dialogue. ", count: 20)

    static func settings(_ mode: SummarizationSettingsModel.SummarizationMode) -> SummarizationSettings {
        var s = SummarizationSettings.defaults
        s.enabled = mode != .off
        s.automaticOnEnd = mode == .automatic
        return s
    }

    /// A coordinator over `dir` whose notes and log stay inside it.
    static func coordinator(_ settings: SummarizationSettings, dir: URL) -> SummarizationCoordinator {
        SummarizationCoordinator(
            settingsProvider: { settings },
            keyResolver: KeyResolver(environment: [:], secrets: FakeSecrets()),
            transport: FakeTransport(json: "{}"),
            notesDirectory: { _ in dir.appendingPathComponent("notes", isDirectory: true) },
            logsDirectory: { dir.appendingPathComponent("logs", isDirectory: true) },
            providerFactory: { _, _, _ in
                StubProvider(result: .success(MeetingSummary(title: "t", overview: "o")))
            }
        )
    }

    /// Write `count` transcripts, long or short at random, and return them.
    static func transcripts(_ count: Int, in dir: URL, rng: inout SplitMix64) throws -> [URL] {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return try (0..<count).map { i in
            let url = dir.appendingPathComponent("Zoom_m\(i)_2026-07-18_10-0\(i % 10)-00.txt")
            try (Bool.random(using: &rng) ? long : "hi").write(to: url, atomically: true, encoding: .utf8)
            return url
        }
    }

    static func logLines(in dir: URL) -> [String] {
        let url = dir.appendingPathComponent("logs").appendingPathComponent(SummarizationLog.fileName)
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        return text.split(separator: "\n").map(String.init)
    }

    @Test("Backfill runs only in Automatic mode; Off and Manual touch nothing")
    func backfillOnlyWhenAutomatic() async throws {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let mode = SummarizationSettingsModel.SummarizationMode.allCases.randomElement(using: &rng)!
            let dir = summTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let transcriptsDir = dir.appendingPathComponent("transcripts", isDirectory: true)
            let count = Int.random(in: 1...6, using: &rng)
            _ = try Self.transcripts(count, in: transcriptsDir, rng: &rng)
            let coordinator = Self.coordinator(Self.settings(mode), dir: dir)

            await coordinator.backfill(transcriptsDirectory: transcriptsDir)

            let ran = Self.logLines(in: dir).count
            #expect(ran == (mode == .automatic ? count : 0), "seed \(seed) mode \(mode.rawValue) ran \(ran) of \(count)")
            if mode != .automatic {
                #expect(coordinator.status == .idle, "seed \(seed) mode \(mode.rawValue)")
            }
        }
    }

    @Test("A Summarize press while off says why and logs one skipped line")
    func offSaysWhy() async throws {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let dir = summTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let urls = try Self.transcripts(Int.random(in: 1...4, using: &rng), in: dir.appendingPathComponent("t"), rng: &rng)
            let url = urls.randomElement(using: &rng)!
            let coordinator = Self.coordinator(Self.settings(.off), dir: dir)

            await coordinator.summarize(url: url, context: .fromTranscript(url))

            #expect(coordinator.status == .skipped(SummarizationCoordinator.offSkipReason), "seed \(seed)")
            let lines = Self.logLines(in: dir)
            #expect(lines.count == 1, "seed \(seed) lines \(lines.count)")
            let entry = try JSONDecoder.iso8601.decode(SummarizationLogEntry.self, from: Data((lines.first ?? "{}").utf8))
            #expect(entry.outcome == "skipped", "seed \(seed)")
            #expect(entry.detail == SummarizationCoordinator.offSkipReason, "seed \(seed)")
            #expect(!SummaryStore(directory: dir.appendingPathComponent("notes")).hasSummary(forTranscript: url), "seed \(seed)")
        }
    }

    @Test("Summarize controls are disabled exactly when the mode is Off")
    func controlsFollowMode() {
        let model = SummarizationSettingsModel(settingsURL: nil, secrets: FakeSecrets(), environment: [:])
        var rng = SplitMix64(seed: 7)
        for _ in 0..<60 {
            let mode = SummarizationSettingsModel.SummarizationMode.allCases.randomElement(using: &rng)!
            model.mode = mode
            #expect(model.summariesOff == (mode == .off), "\(mode.rawValue)")
        }
    }

    @Test("Backfill runs once per app model, however often the window reopens")
    func backfillOncePerLaunch() async throws {
        for seed in Self.seeds.prefix(15) {
            var rng = SplitMix64(seed: seed)
            let dir = summTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let transcriptsDir = dir.appendingPathComponent("transcripts", isDirectory: true)
            let count = Int.random(in: 1...5, using: &rng)
            _ = try Self.transcripts(count, in: transcriptsDir, rng: &rng)
            let coordinator = Self.coordinator(Self.settings(.automatic), dir: dir)
            let model = AppModel(
                engine: CaptureEngine(
                    source: NullMeetingSource(),
                    store: TranscriptStore(directory: transcriptsDir),
                    authorizer: AlwaysTrustedAuthorizer()
                ),
                summarizer: coordinator,
                capture: CaptureSettingsModel(settingsURL: nil),
                summarization: SummarizationSettingsModel(settingsURL: nil, secrets: FakeSecrets(), environment: [:]),
                onboarding: OnboardingModel(settingsURL: nil)
            )
            // Never started: backfill must work before `start()`, as the
            // window's task can run first.
            let reopens = Int.random(in: 2...5, using: &rng)
            for _ in 0..<reopens { await model.backfill() }

            // Short transcripts log a skip and long ones write a note, so each
            // backfill pass would add `count` more lines if it ran again.
            let lines = Self.logLines(in: dir).count
            #expect(lines == count, "seed \(seed) reopens \(reopens) lines \(lines) of \(count)")
        }
    }
}

private extension JSONDecoder {
    static var iso8601: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
