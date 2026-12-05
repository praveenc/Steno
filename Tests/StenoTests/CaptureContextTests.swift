import AppKit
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
            notesDirectory: { _ in summariesDir },
            logsDirectory: { summariesDir.appendingPathComponent("logs") }
        ) { _, _, _ in
            StubProvider(result: .success(MeetingSummary(title: "AI title", overview: "x")))
        }
        // The app model hands its Settings model to the summarizer; a model with
        // no file keeps the defaults (automatic) and never reads ~/.steno.
        let model = AppModel(engine: engine, summarizer: coordinator, capture: watchingOff(),
                             summarization: settings(.automatic), onboarding: OnboardingModel(settingsURL: nil))
        // The hand-off is wired in start(), on the process-lifetime model, so it
        // survives the main window closing. Drive it through that wiring rather
        // than calling the handler directly.
        model.start()

        let base = Date(timeIntervalSinceReferenceDate: 6_000_000)
        // Tick 1: OLD meeting starts.
        engine.tick(now: base)
        // Tick 2: switch to NEW. OLD is finalized (lastSaved = OLD paired with
        // OLD context), and activeSession becomes NEW, both in this one tick.
        // Finalize invokes the saved-transcript callback, which the model wired
        // to the summarizer.
        engine.tick(now: base.addingTimeInterval(2))
        let saved = try #require(engine.lastSaved)
        let oldURL = saved.url

        // Await the fire-and-forget summarization.
        let store = SummaryStore(directory: summariesDir)
        try await waitUntil { store.hasSummary(forTranscript: oldURL) }

        let note = try #require(store.index()[oldURL.lastPathComponent])
        #expect(note.title == "Weekly Sync")
    }

    @Test("Finalizing for quit writes the sidecar and hands the transcript over")
    func quitFinalizesActiveSession() throws {
        let transcriptsDir = tempDir()
        let summariesDir = tempDir()
        defer {
            try? FileManager.default.removeItem(at: transcriptsDir)
            try? FileManager.default.removeItem(at: summariesDir)
        }
        let source = FakeMeetingSource([
            MeetingObservation(platform: .zoom, meetingId: "m-1",
                               rawTitle: "Weekly Sync", transcriptText: longText),
        ])
        let engine = CaptureEngine(
            source: source,
            store: TranscriptStore(directory: transcriptsDir),
            authorizer: AlwaysTrustedAuthorizer(),
            graceWindow: 90,
            calendar: .current
        )
        var handed: [SavedTranscript] = []
        let coordinator = SummarizationCoordinator(
            settingsProvider: { var s = SummarizationSettings.defaults; s.enabled = false; return s },
            keyResolver: KeyResolver(environment: [:], secrets: FakeSecrets(values: [:])),
            transport: FakeTransport(json: "{}"),
            notesDirectory: { _ in summariesDir },
            logsDirectory: { summariesDir.appendingPathComponent("logs") }
        )
        let model = AppModel(engine: engine, summarizer: coordinator, capture: watchingOff(),
                             summarization: settings(.off), onboarding: OnboardingModel(settingsURL: nil))
        model.start()
        // Observe the hand-off beside the model's own wiring, so the test sees
        // what the summarizer would have been given.
        let modelHandler = engine.onTranscriptSaved
        engine.onTranscriptSaved = { saved in handed.append(saved); modelHandler?(saved) }

        engine.tick(now: Date(timeIntervalSinceReferenceDate: 6_000_000))
        #expect(engine.phase == .capturing)

        // What the app's willTerminateNotification observer calls. The
        // notification itself is not posted here: it is process-wide, and every
        // AppModel alive in the test process (other suites run in parallel)
        // would finalize whatever it was in the middle of.
        model.finalizeForTermination()

        #expect(engine.activeSession == nil)
        #expect(engine.phase == .idle)
        let saved = try #require(engine.lastSaved)
        #expect(handed == [saved])
        #expect(FileManager.default.fileExists(atPath: TranscriptSidecar.url(forTranscript: saved.url).path))
    }

    /// A capture settings model with automatic watching off, so `AppModel.start()`
    /// wires everything but starts no poll timer; the tests drive `tick` by hand.
    private func settings(_ mode: SummarizationSettingsModel.SummarizationMode) -> SummarizationSettingsModel {
        let model = SummarizationSettingsModel(settingsURL: nil, secrets: FakeSecrets(), environment: [:])
        model.mode = mode
        return model
    }

    private func watchingOff() -> CaptureSettingsModel {
        let capture = CaptureSettingsModel(settingsURL: nil)
        capture.startWatchingOnLaunch = false
        return capture
    }

    /// Poll a condition on the main actor until true or a bounded timeout. The
    /// timeout is a hang guard, not a latency assertion: under the full parallel
    /// suite the main actor is contended (the render tests hold it for seconds),
    /// and the summarization runs through two deferred Tasks on that actor, so a
    /// tight deadline fails on scheduling alone.
    private func waitUntil(
        timeout: TimeInterval = 15,
        _ condition: @MainActor () -> Bool
    ) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            if Date() > deadline { Issue.record("condition not met within \(timeout)s"); return }
            try await Task.sleep(nanoseconds: 5_000_000)
        }
    }
}
