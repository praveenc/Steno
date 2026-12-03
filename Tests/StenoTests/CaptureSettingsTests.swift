import Foundation
import Testing
@testable import StenoCore

/// A unique, empty temporary directory for a single test.
private func captureTempDir() -> URL {
    URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("StenoCaptureTests-\(UUID().uuidString)", isDirectory: true)
}

/// An authorizer whose trust can flip between checks, for late-grant tests.
final class ToggleAuthorizer: AccessibilityAuthorizing, @unchecked Sendable {
    var trusted: Bool
    init(trusted: Bool) { self.trusted = trusted }
    var isTrusted: Bool { trusted }
    func requestPrompt() {}
    func openSettings() {}
}

@Suite("Capture settings")
struct CaptureSettingsTests {
    @Test("Clamps the grace window into the allowed range")
    func clampsGrace() {
        #expect(CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: 5).graceWindowSeconds == 30)
        #expect(CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: 500).graceWindowSeconds == 180)
        #expect(CaptureSettings(startWatchingOnLaunch: true, graceWindowSeconds: 75).graceWindowSeconds == 75)
    }

    @Test("Defaults are watch-on-launch with a 60 second grace window")
    func defaults() {
        #expect(CaptureSettings.defaults.startWatchingOnLaunch == true)
        #expect(CaptureSettings.defaults.graceWindowSeconds == 60)
    }

    @Test("Round trips through save and load")
    func roundTrip() throws {
        let dir = captureTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("capture-settings.json")
        let saved = CaptureSettings(startWatchingOnLaunch: false, graceWindowSeconds: 90)
        try saved.save(to: url)
        let loaded = CaptureSettings.load(from: url)
        #expect(loaded == saved)
        #expect(loaded.startWatchingOnLaunch == false)
        #expect(loaded.graceWindowSeconds == 90)
    }

    @Test("A missing file loads defaults")
    func missingFile() {
        let url = captureTempDir().appendingPathComponent("nope.json")
        #expect(CaptureSettings.load(from: url) == .defaults)
    }
}

@MainActor
@Suite("App model launch")
struct AppModelTests {
    /// An app model whose summarization and onboarding state live in temporary
    /// locations, so these tests never read the user's ~/.steno or Keychain.
    private func makeAppModel(engine: CaptureEngine, capture: CaptureSettingsModel) -> AppModel {
        AppModel(
            engine: engine,
            summarizer: isolatedCoordinator(),
            capture: capture,
            summarization: SummarizationSettingsModel(settingsURL: nil, secrets: FakeSecrets(), environment: [:]),
            onboarding: OnboardingModel(settingsURL: nil)
        )
    }

    private func makeEngine(trusted: Bool) -> CaptureEngine {
        CaptureEngine(
            source: NullMeetingSource(),
            store: TranscriptStore(directory: captureTempDir()),
            authorizer: trusted ? AlwaysTrustedAuthorizer() : AlwaysUntrustedAuthorizer()
        )
    }

    @Test("Starts watching on launch when enabled and permitted")
    func autoStartsWhenPermitted() {
        let engine = makeEngine(trusted: true)
        let capture = CaptureSettingsModel(settingsURL: nil)   // defaults: on, 60
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == true)
        #expect(engine.graceWindowSeconds == 60)
    }

    @Test("Does not watch on launch when auto-start is off")
    func noAutoStartWhenDisabled() {
        let engine = makeEngine(trusted: true)
        let capture = CaptureSettingsModel(settingsURL: nil)
        capture.startWatchingOnLaunch = false
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == false)
        #expect(engine.phase == .idle)
    }

    @Test("Stays in needs-permission at launch when not trusted")
    func gatedByPermission() {
        let engine = makeEngine(trusted: false)
        let capture = CaptureSettingsModel(settingsURL: nil)   // auto-start on
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == false)
        #expect(engine.phase == .needsPermission)
    }

    @Test("A grace window change after launch applies to the live engine")
    func liveGraceChange() {
        let engine = makeEngine(trusted: true)
        let capture = CaptureSettingsModel(settingsURL: nil)   // grace 60
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.graceWindowSeconds == 60)
        capture.graceWindowSeconds = 120
        #expect(engine.graceWindowSeconds == 120)
    }

    @Test("Start is idempotent")
    func startIdempotent() {
        let engine = makeEngine(trusted: true)
        let capture = CaptureSettingsModel(settingsURL: nil)
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == true)
    }

    @Test("A late permission grant resumes watching")
    func resumesWatchingAfterLateGrant() {
        let auth = ToggleAuthorizer(trusted: false)
        let engine = CaptureEngine(
            source: NullMeetingSource(),
            store: TranscriptStore(directory: captureTempDir()),
            authorizer: auth
        )
        let capture = CaptureSettingsModel(settingsURL: nil)   // watch on launch
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == false)
        #expect(engine.phase == .needsPermission)

        auth.trusted = true
        model.refreshAndResume()
        #expect(engine.isPolling == true)
        #expect(engine.phase == .idle)
    }

    @Test("Turning off start-on-launch stops watching")
    func togglingOffStopsWatching() {
        let engine = makeEngine(trusted: true)
        let capture = CaptureSettingsModel(settingsURL: nil)
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == true)

        capture.startWatchingOnLaunch = false
        #expect(engine.isPolling == false)
    }

    @Test("Turning on start-on-launch resumes watching")
    func togglingOnResumesWatching() {
        let engine = makeEngine(trusted: true)
        let capture = CaptureSettingsModel(settingsURL: nil)
        capture.startWatchingOnLaunch = false
        let model = makeAppModel(engine: engine, capture: capture)
        model.start()
        defer { engine.stopPolling() }
        #expect(engine.isPolling == false)

        capture.startWatchingOnLaunch = true
        #expect(engine.isPolling == true)
    }
}

@MainActor
@Suite("App model and the Notes list")
struct AppModelNotesListTests {
    /// 2026-12-02 10:31: a Slack huddle started a session, captured no lines,
    /// and ended. The engine removed its empty transcript, but the Notes list
    /// had scanned the file while recording and kept an "Untitled meeting" row
    /// for a file that no longer existed.
    @Test("A session that ends with no lines leaves no row in the Notes list")
    func emptySessionLeavesNoRow() async {
        let dir = captureTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let empty = MeetingObservation(platform: .slack, meetingId: "", rawTitle: "Huddle: Saba", captions: [])
        let engine = CaptureEngine(
            source: FakeMeetingSource([empty, empty, nil, nil]),
            store: TranscriptStore(directory: dir),
            authorizer: AlwaysTrustedAuthorizer(),
            graceWindow: 30
        )
        let model = AppModel(
            engine: engine,
            summarizer: isolatedCoordinator(),
            capture: CaptureSettingsModel(settingsURL: nil),
            summarization: SummarizationSettingsModel(settingsURL: nil, secrets: FakeSecrets(), environment: [:]),
            onboarding: OnboardingModel(settingsURL: nil)
        )
        // Wire the app model (the saved-transcript hand-off) without its poll
        // loop: launch auto-start is off, so the test drives every tick.
        model.capture.startWatchingOnLaunch = false
        model.start()
        let t0 = Date(timeIntervalSinceReferenceDate: 9_000_000)
        engine.tick(now: t0)
        engine.tick(now: t0.addingTimeInterval(1.5))
        await model.notes.refresh()   // the list scans while the huddle is live
        #expect(model.notes.entries.count == 1)
        engine.tick(now: t0.addingTimeInterval(3))     // gone: grace starts
        engine.tick(now: t0.addingTimeInterval(200))   // past the grace window: ends
        #expect(engine.activeSession == nil)
        await model.discardRefresh?.value
        #expect(model.notes.entries.isEmpty)
    }
}
