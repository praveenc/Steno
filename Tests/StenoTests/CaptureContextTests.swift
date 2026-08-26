import Foundation
import Testing
@testable import StenoCore

// Reproduces the session-context desync: on a platform switch the engine
// finalizes the OLD transcript (setting lastSavedURL) and begins the NEW session
// (setting activeSession) in one tick. RootView wires these to two independent
// .onChange handlers whose fire order is unspecified. When the activeSession
// handler runs first, the OLD transcript is summarized with the NEW meeting's
// context. This test drives that adverse order end to end and asserts the note
// written for the OLD transcript carries the OLD meeting's title.

@MainActor
@Suite("Capture context pairing")
struct CaptureContextTests {
    private func tempDir() -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("StenoCtx-\(UUID().uuidString)", isDirectory: true)
    }

    private let longText = String(
        repeating: "Alice: this is a substantive line of meeting dialogue. ", count: 8
    )

    @Test("A platform switch summarizes the old transcript with its own title")
    func switchPairsOldTranscriptWithOldContext() async throws {
        let transcriptsDir = tempDir()
        let summariesDir = tempDir()
        defer {
            try? FileManager.default.removeItem(at: transcriptsDir)
            try? FileManager.default.removeItem(at: summariesDir)
        }

        // Two back-to-back meetings with distinct, real titles and ids.
        let source = FakeMeetingSource([
            MeetingObservation(platform: .zoom, meetingId: "m-old",
                               rawTitle: "Weekly Sync", transcriptText: longText),
            MeetingObservation(platform: .zoom, meetingId: "m-new",
                               rawTitle: "Design Review", transcriptText: longText),
        ])
        let engine = CaptureEngine(
            source: source,
            store: TranscriptStore(directory: transcriptsDir),
            authorizer: AlwaysTrustedAuthorizer(),
            graceWindow: 90,
            calendar: .current
        )
        let coordinator = SummarizationCoordinator(
            settingsProvider: { .defaults },
            keyResolver: KeyResolver(environment: [:], secrets: FakeSecrets(values: [:])),
            transport: FakeTransport(json: "{}"),
            notesDirectory: { summariesDir },
            logsDirectory: { summariesDir.appendingPathComponent("logs") }
        ) { _, _, _ in
            StubProvider(result: .success(MeetingSummary(title: "AI title", overview: "x")))
        }
        let model = AppModel(engine: engine, summarizer: coordinator)

        let base = Date(timeIntervalSinceReferenceDate: 6_000_000)
        // Tick 1: OLD meeting starts.
        engine.tick(now: base)
        // Tick 2: switch to NEW. OLD is finalized (lastSaved = OLD paired with
        // OLD context), and activeSession becomes NEW, both in this one tick.
        engine.tick(now: base.addingTimeInterval(2))
        let saved = try #require(engine.lastSaved)
        let oldURL = saved.url

        // The paired value carries the OLD meeting's context regardless of the
        // fact that a NEW session is now active.
        await model.handleTranscriptSaved(engine.lastSaved)

        // Await the fire-and-forget summarization.
        let store = SummaryStore(directory: summariesDir)
        try await waitUntil { store.hasSummary(forTranscript: oldURL) }

        let note = try #require(store.index()[oldURL.lastPathComponent])
        #expect(note.title == "Weekly Sync")
    }

    /// Poll a condition on the main actor until true or a bounded timeout.
    private func waitUntil(
        timeout: TimeInterval = 2,
        _ condition: @MainActor () -> Bool
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            if Date() > deadline { Issue.record("condition not met within \(timeout)s"); return }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
    }
}
