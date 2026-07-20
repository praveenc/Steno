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
    env: [String: String] = ["AWS_BEARER_TOKEN_BEDROCK": "tok"],
    providerFactory: @escaping (SummarizationSettings, String, HTTPTransport) -> SummarizationProvider
) -> SummarizationCoordinator {
    SummarizationCoordinator(
        settingsProvider: { settings },
        keyResolver: KeyResolver(environment: env, secrets: FakeSecrets(values: [:])),
        transport: FakeTransport(json: "{}"),
        notesDirectory: { summariesDir },
        providerFactory: providerFactory
    )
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
}
