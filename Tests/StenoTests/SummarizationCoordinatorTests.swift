import Foundation
import Testing
@testable import StenoCore

private let longTranscript = String(
    repeating: "Alice: this is a line of meeting dialogue. ", count: 20
)

@MainActor
private func writeTranscript(
    _ text: String,
    in dir: URL,
    name: String = "Zoom_m1_2026-07-18_10-00-00.txt"
) -> URL {
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let url = dir.appendingPathComponent(name)
    try? Data(text.utf8).write(to: url)
    return url
}

private func sampleSummary() -> MeetingSummary {
    MeetingSummary(title: "Weekly sync", overview: "Talked.", keyPoints: ["A point"])
}

private let ctx = MeetingContext(title: "Weekly sync", platform: "Zoom", date: Date())

@MainActor
private func makeCoordinator(
    settings: SummarizationSettings,
    summariesDir: URL,
    logsDir: URL = summTempDir().appendingPathComponent("logs", isDirectory: true),
    env: [String: String] = ["AWS_BEARER_TOKEN_BEDROCK": "tok"],
    providerFactory: @escaping (SummarizationSettings, String, HTTPTransport) -> SummarizationProvider
) -> SummarizationCoordinator {
    SummarizationCoordinator(
        settingsProvider: { settings },
        keyResolver: KeyResolver(environment: env, secrets: FakeSecrets(values: [:])),
        transport: FakeTransport(json: "{}"),
        notesDirectory: { summariesDir },
        logsDirectory: { logsDir },
        providerFactory: providerFactory
    )
}

/// Decode the last JSON line of the summarization log in `dir`. Each logging
/// test drives exactly one attempt, so the last line is that attempt's entry.
private func onlyLogEntry(in dir: URL) throws -> SummarizationLogEntry {
    let url = dir.appendingPathComponent(SummarizationLog.fileName)
    let text = try String(contentsOf: url, encoding: .utf8)
    let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try decoder.decode(SummarizationLogEntry.self, from: Data(lines[lines.count - 1].utf8))
}

@Suite("Summarization coordinator")
@MainActor
struct SummarizationCoordinatorTests {
    @Test("Success writes exactly one summary file and reports done")
    func success() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let store = SummaryStore(directory: summaries)
        let coordinator = makeCoordinator(
            settings: .defaults,
            summariesDir: summaries
        ) { _, _, _ in StubProvider(result: .success(sampleSummary())) }

        await coordinator.summarize(url: transcript, context: ctx)

        #expect(store.hasSummary(forTranscript: transcript))
        if case .done = coordinator.status {} else {
            Issue.record("expected done, got \(coordinator.status)")
        }
    }

    @Test("A real context title overrides the AI title for the note")
    func realTitleOverridesAITitle() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let store = SummaryStore(directory: summaries)
        let coordinator = makeCoordinator(
            settings: .defaults,
            summariesDir: summaries
        ) { _, _, _ in StubProvider(result: .success(sampleSummary())) }

        let scheduled = MeetingContext(
            title: "Fruitstand - Weekly All Team Call", platform: "Zoom", date: Date()
        )
        await coordinator.summarize(url: transcript, context: scheduled)

        let note = try #require(store.index()[transcript.lastPathComponent])
        #expect(note.title == "Fruitstand - Weekly All Team Call")
        #expect(note.url.lastPathComponent.contains("Fruitstand - Weekly All Team Call"))
    }

    @Test("A fallback context title leaves the AI title in place")
    func fallbackTitleKeepsAITitle() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let store = SummaryStore(directory: summaries)
        let coordinator = makeCoordinator(
            settings: .defaults,
            summariesDir: summaries
        ) { _, _, _ in StubProvider(result: .success(sampleSummary())) }

        let untitled = MeetingContext(
            title: TitleHygiene.fallback, platform: "Zoom", date: Date()
        )
        await coordinator.summarize(url: transcript, context: untitled)

        let note = try #require(store.index()[transcript.lastPathComponent])
        #expect(note.title == "Weekly sync")
    }

    @Test("Disabled configuration writes nothing and stays idle")
    func disabled() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        var settings = SummarizationSettings.defaults
        settings.enabled = false
        let coordinator = makeCoordinator(
            settings: settings,
            summariesDir: summaries
        ) { _, _, _ in StubProvider(result: .success(sampleSummary())) }

        await coordinator.summarize(url: transcript, context: ctx)

        #expect(!SummaryStore(directory: summaries).hasSummary(forTranscript: transcript))
        #expect(coordinator.status == .idle)
    }

    @Test("No resolvable key reports not-configured and writes nothing")
    func notConfigured() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        // The SigV4 default profile always resolves a sentinel, so exercise the
        // not-configured guard with an environment reference that is unset.
        var settings = SummarizationSettings.defaults
        settings.keyReference = .environment("MISSING")
        let coordinator = makeCoordinator(
            settings: settings,
            summariesDir: summaries,
            env: [:]
        ) { _, _, _ in StubProvider(result: .success(sampleSummary())) }

        await coordinator.summarize(url: transcript, context: ctx)

        #expect(!SummaryStore(directory: summaries).hasSummary(forTranscript: transcript))
        #expect(coordinator.status == .notConfigured)
    }

    @Test("A transcript below the minimum length is skipped")
    func tooShort() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript("hi", in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let coordinator = makeCoordinator(
            settings: .defaults,
            summariesDir: summaries
        ) { _, _, _ in StubProvider(result: .success(sampleSummary())) }

        await coordinator.summarize(url: transcript, context: ctx)

        #expect(!SummaryStore(directory: summaries).hasSummary(forTranscript: transcript))
        if case .skipped = coordinator.status {} else {
            Issue.record("expected skipped, got \(coordinator.status)")
        }
    }

    @Test("A provider failure is recorded and never writes a file")
    func providerFailure() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let coordinator = makeCoordinator(
            settings: .defaults,
            summariesDir: summaries
        ) { _, _, _ in StubProvider(result: .failure(.noAccess("no model access"))) }

        await coordinator.summarize(url: transcript, context: ctx)

        #expect(!SummaryStore(directory: summaries).hasSummary(forTranscript: transcript))
        if case .failed = coordinator.status {} else {
            Issue.record("expected failed, got \(coordinator.status)")
        }
    }

    @Test("Overlapping submissions run one at a time")
    func singleFlight() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let t1 = writeTranscript(longTranscript, in: dir, name: "Zoom_a_2026-07-18_10-00-00.txt")
        let t2 = writeTranscript(longTranscript, in: dir, name: "Zoom_b_2026-07-18_11-00-00.txt")
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let tracker = ConcurrencyTracker()
        let coordinator = makeCoordinator(
            settings: .defaults,
            summariesDir: summaries
        ) { _, _, _ in TrackingProvider(tracker: tracker, summary: sampleSummary()) }

        let a = Task { await coordinator.summarize(url: t1, context: ctx) }
        let b = Task { await coordinator.summarize(url: t2, context: ctx) }
        await a.value
        await b.value

        #expect(await tracker.maxObserved == 1)
        let store = SummaryStore(directory: summaries)
        #expect(store.hasSummary(forTranscript: t1))
        #expect(store.hasSummary(forTranscript: t2))
    }

    @Test("Backfill summarizes only transcripts that lack a note")
    func backfill() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcripts = dir.appendingPathComponent("transcripts", isDirectory: true)
        let t1 = writeTranscript(longTranscript, in: transcripts, name: "Zoom_a_2026-07-18_10-00-00.txt")
        let t2 = writeTranscript(longTranscript, in: transcripts, name: "Zoom_b_2026-07-18_11-00-00.txt")
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let store = SummaryStore(directory: summaries)
        // t1 already has a note; backfill should leave it and only summarize t2.
        // The stub would retitle t1 to "Weekly sync" if it re-summarized, so the
        // title staying "existing" proves t1 was skipped.
        try store.write(
            summary: MeetingSummary(title: "existing", overview: "prior"),
            forTranscript: t1,
            date: ctx.date,
            platform: "Zoom"
        )

        let coordinator = makeCoordinator(
            settings: .defaults,
            summariesDir: summaries
        ) { _, _, _ in StubProvider(result: .success(sampleSummary())) }

        await coordinator.backfill(transcriptsDirectory: transcripts)

        #expect(store.index()[t1.lastPathComponent]?.title == "existing")
        #expect(store.hasSummary(forTranscript: t2))
    }

    @Test("A successful summarization logs a done entry")
    func logsDone() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let logs = dir.appendingPathComponent("logs", isDirectory: true)
        let coordinator = makeCoordinator(
            settings: .defaults,
            summariesDir: summaries,
            logsDir: logs
        ) { _, _, _ in StubProvider(result: .success(sampleSummary())) }

        await coordinator.summarize(url: transcript, context: ctx)

        let entry = try onlyLogEntry(in: logs)
        #expect(entry.outcome == "done")
        #expect(entry.transcript == transcript.lastPathComponent)
        #expect(entry.provider == "bedrockRuntimeSigV4")
        #expect(entry.noteFile != nil)
        #expect(entry.detail == nil)
    }

    @Test("A provider failure logs a failed entry with its reason")
    func logsFailure() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let logs = dir.appendingPathComponent("logs", isDirectory: true)
        let coordinator = makeCoordinator(
            settings: .defaults,
            summariesDir: summaries,
            logsDir: logs
        ) { _, _, _ in StubProvider(result: .failure(.noAccess("no model access"))) }

        await coordinator.summarize(url: transcript, context: ctx)

        let entry = try onlyLogEntry(in: logs)
        #expect(entry.outcome == "failed")
        #expect(entry.noteFile == nil)
        #expect(entry.detail?.contains("no model access") == true)
    }

    @Test("A too-short transcript logs a skipped entry")
    func logsSkipped() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript("hi", in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let logs = dir.appendingPathComponent("logs", isDirectory: true)
        let coordinator = makeCoordinator(
            settings: .defaults,
            summariesDir: summaries,
            logsDir: logs
        ) { _, _, _ in StubProvider(result: .success(sampleSummary())) }

        await coordinator.summarize(url: transcript, context: ctx)

        let entry = try onlyLogEntry(in: logs)
        #expect(entry.outcome == "skipped")
        #expect(entry.noteFile == nil)
    }

    @Test("A missing key logs a notConfigured entry")
    func logsNotConfigured() async throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let logs = dir.appendingPathComponent("logs", isDirectory: true)
        var settings = SummarizationSettings.defaults
        settings.keyReference = .environment("MISSING")
        let coordinator = makeCoordinator(
            settings: settings,
            summariesDir: summaries,
            logsDir: logs,
            env: [:]
        ) { _, _, _ in StubProvider(result: .success(sampleSummary())) }

        await coordinator.summarize(url: transcript, context: ctx)

        let entry = try onlyLogEntry(in: logs)
        #expect(entry.outcome == "notConfigured")
        #expect(entry.noteFile == nil)
    }

    @Test("Anthropic settings drive the real factory end to end with the stored key")
    func anthropicEndToEnd() async throws {
        // The only test that exercises the whole chain together: settings, key
        // resolution from the Keychain, the default provider factory, the
        // Anthropic provider, and the transport. Everything else stubs the
        // provider.
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = writeTranscript(longTranscript, in: dir)
        let summaries = dir.appendingPathComponent("summaries", isDirectory: true)
        let logs = dir.appendingPathComponent("logs", isDirectory: true)
        let settingsURL = dir.appendingPathComponent("summarization-settings.json")

        // Configure through the model, as the picker does, then save a key.
        let secrets = FakeSecrets()
        let model = SummarizationSettingsModel(settingsURL: settingsURL, secrets: secrets, environment: [:])
        model.selectProvider(.anthropicMessages)
        model.saveKey("sk-ant-live")
        let settings = SummarizationSettings.load(from: settingsURL)
        #expect(settings.providerFamily == .anthropicMessages)

        let envelope = """
        { "content": [ { "type": "text", "text": \(jsonString(sampleSummaryJSON)) } ] }
        """
        let transport = FakeTransport(json: envelope)
        let coordinator = SummarizationCoordinator(
            settingsProvider: { settings },
            keyResolver: KeyResolver(environment: [:], secrets: secrets),
            transport: transport,
            notesDirectory: { summaries },
            logsDirectory: { logs }
        )

        await coordinator.summarize(url: transcript, context: ctx)

        let req = try #require(transport.lastRequest)
        #expect(req.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(req.value(forHTTPHeaderField: "x-api-key") == "sk-ant-live")
        #expect(req.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(req.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
        let body = String(data: req.httpBody ?? Data(), encoding: .utf8) ?? ""
        #expect(body.contains("\"model\":\"\(AnthropicMessagesProvider.defaultModel)\""))

        #expect(SummaryStore(directory: summaries).hasSummary(forTranscript: transcript))
        if case .done = coordinator.status {} else {
            Issue.record("expected done, got \(coordinator.status)")
        }
        let entry = try onlyLogEntry(in: logs)
        #expect(entry.outcome == "done")
        #expect(entry.provider == "anthropicMessages")

        // The key went to the secret store and nowhere else.
        let raw = try String(contentsOf: settingsURL, encoding: .utf8)
        #expect(!raw.contains("sk-ant-live"))
        let logText = try String(contentsOf: logs.appendingPathComponent(SummarizationLog.fileName), encoding: .utf8)
        #expect(!logText.contains("sk-ant-live"))
    }
}

/// Encode `text` as a JSON string literal, quotes included, for embedding model
/// output inside a hand-written response envelope.
private func jsonString(_ text: String) -> String {
    let data = try! JSONEncoder().encode(text)
    return String(decoding: data, as: UTF8.self)
}
