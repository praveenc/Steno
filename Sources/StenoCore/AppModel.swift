import AppKit
import Foundation
import Observation

/// Owns the capture and summarization lifecycle for the whole app, above the
/// individual surfaces, so watching and summarize-on-end keep running no matter
/// which surface is showing.
///
/// The status indicator reads and drives `engine`; the app wires the engine's
/// saved-transcript signal to the summarizer here, once, rather than in a view
/// that unmounts when the user switches surfaces. It also owns the shared
/// summarization settings and the onboarding model, so Settings and the guided
/// setup flow read and write one source of truth.
@MainActor
@Observable
public final class AppModel {
    let engine: CaptureEngine
    let summarizer: SummarizationCoordinator
    let capture: CaptureSettingsModel
    let summarization: SummarizationSettingsModel
    let onboarding: OnboardingModel
    let notes: NotesBrowserModel
    /// The Settings page's "Saved" mark, set by any settings change.
    let saved = SavedIndicator()
    /// The Notes rescan started when a session with no lines discarded its
    /// file; kept so a test can await it instead of guessing a delay.
    @ObservationIgnored private(set) var discardRefresh: Task<Void, Never>?

    /// The page the main window shows. Lifted here from the shell so the
    /// sidebar's gear, the Settings menu command (declared at the Scene level,
    /// above the view tree), and the menu bar panel drive one source of truth.
    public var surface: Surface = .notes

    /// Whether this build is ad-hoc signed, which loses the permission grants on
    /// every rebuild; the permission texts mention rebuilds only then.
    /// Settable so tests and snapshots show both.
    var isAdHocSigned = SigningIdentity.isAdHoc

    /// The Settings section shown when `surface` is `.settings`.
    var settingsCategory: SettingsCategory = .general

    /// Show the AI Provider section of the Settings page, for a summary that
    /// cannot run until a provider is set up.
    func showProviderSettings() {
        settingsCategory = .provider
        surface = .settings
    }

    /// The capture state every status presentation reads: the toolbar status
    /// capsule, its detail popover, the menu bar panel, and the menu bar icon. Derived once
    /// here, where the engine already lives, so no two visible presentations can
    /// disagree about the current state.
    ///
    /// Observation is unaffected by centralizing it: the engine properties are
    /// still read during each caller's body evaluation, so each view's
    /// dependencies are exactly what they were when it derived its own state.
    ///
    /// Internal, like `CapturePillState` itself. Only the SF Symbol below has to
    /// cross the target boundary for the app's `MenuBarExtra` label.
    var captureState: CapturePillState {
        CapturePillState.derive(
            phase: engine.phase,
            isPolling: engine.isPolling,
            session: engine.activeSession,
            captionsMissing: engine.captionsMissing
        )
    }

    /// The SF Symbol the menu bar icon should show for the current capture state.
    /// Reading it through the observable model keeps the `MenuBarExtra` label
    /// (declared in the app entry point) reactive to capture-state changes.
    public var menuBarSymbol: String { captureState.menuBarSymbol }

    @ObservationIgnored private var didStart = false
    /// Backfill runs once per process. Its caller is the main window's task,
    /// which runs again each time the window reopens from the menu bar.
    @ObservationIgnored private var didBackfill = false
    /// Keeps the quit observer registered for the life of the process; nothing
    /// removes it, since the model lives until the app exits.
    @ObservationIgnored private var terminationObserver: NSObjectProtocol?

    /// The app entry point creates the shared model with no arguments; the
    /// injectable designated initializer below stays internal for tests.
    public convenience init() {
        self.init(engine: .makeDefault())
    }

    init(
        engine: CaptureEngine = .makeDefault(),
        summarizer: SummarizationCoordinator = .makeDefault(),
        capture: CaptureSettingsModel = CaptureSettingsModel(),
        summarization: SummarizationSettingsModel = SummarizationSettingsModel(),
        onboarding: OnboardingModel = OnboardingModel(),
        notes: NotesBrowserModel? = nil
    ) {
        self.engine = engine
        self.summarizer = summarizer
        self.capture = capture
        self.summarization = summarization
        self.onboarding = onboarding
        // The Notes list and the app share one summarization coordinator, so the
        // list's summary status and status banner reflect the same runs the app
        // performs, over the engine's real transcripts directory.
        self.notes = notes ?? NotesBrowserModel(
            transcriptsDirectory: engine.transcriptsDirectory,
            coordinator: summarizer
        )
        // The meeting being recorded is labeled in the list and refused by the
        // summarizer, so no trigger (a row action, launch backfill) can write a
        // partial note. Wired here, not in `start()`, because backfill can run
        // before `start()`. Reading the engine inside the closures keeps both
        // current, and the list's read is tracked by Observation.
        // The summarizer reads the Settings page's in-memory settings, so the
        // two never disagree (the file can be edited outside the app).
        summarizer.settingsProvider = { summarization.settings }
        summarizer.isRecording = { [weak engine] url in
            guard let live = engine?.recordingURL else { return false }
            return SummarizationCoordinator.sameFile(live, url)
        }
        self.notes.recordingProvider = { [weak engine] in
            guard let engine, let url = engine.recordingURL else { return nil }
            return .init(url: url, title: engine.activeSession?.title ?? "")
        }
        // Any saved settings change shows "Saved" on the Settings page. Wired
        // here so a change made during onboarding marks it too.
        let saved = self.saved
        capture.onSaved = { saved.noteChange(at: $0) }
        summarization.onSaved = { saved.noteChange(at: $0) }
    }

    /// One-time launch wiring: prepare notifications, apply the configured grace
    /// window, keep it applied on later changes, start or stop watching when the
    /// launch toggle changes, hand each saved transcript to the summarizer,
    /// finalize on quit, and resume watching now. Idempotent.
    func start() {
        guard !didStart else { return }
        didStart = true
        engine.prepareNotifications()
        engine.setGraceWindow(TimeInterval(capture.graceWindowSeconds))
        capture.onGraceWindowChange = { [weak engine] seconds in
            engine?.setGraceWindow(seconds)
        }
        capture.onStartWatchingChange = { [weak self] enabled in
            guard let self else { return }
            if enabled { self.refreshAndResume() } else { self.engine.stopPolling() }
        }
        // The saved-transcript hand-off lives here, on the process-lifetime
        // model, not on a view: a view's onChange unmounts with its window, and
        // capture keeps running through the menu bar item after the window
        // closes, so a view-bound observer would silently stop automatic
        // summarization exactly when the user is not looking.
        engine.onTranscriptSaved = { [weak self] saved in
            guard let self else { return }
            Task { await self.handleTranscriptSaved(saved) }
        }
        // A session with no lines removes its empty file; rescan so its row,
        // scanned while the meeting was live, does not outlive the file.
        engine.onTranscriptDiscarded = { [weak self] _ in
            guard let self else { return }
            self.discardRefresh = Task { await self.notes.refresh() }
        }
        // A quit during a meeting (menu bar Quit, Command-Q, the Dock) must
        // finalize like a normal meeting end: sidecar, notification, and the
        // saved transcript for launch-time backfill to pick up. SwiftUI's Window
        // scene has no applicationShouldTerminate hook, and this notification
        // fires on every quit path before the process exits.
        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.finalizeForTermination()
            }
        }
        refreshAndResume()
    }

    /// What the quit path does: finalize the active session so the transcript
    /// carries its sidecar and is handed to the summarizer. Exposed so a test
    /// can exercise it directly; posting the real termination notification is
    /// process-wide and would reach every live model in the test process.
    func finalizeForTermination() {
        engine.finishCurrentSession()
    }

    /// Re-check permission and resume watching if it should be running but is
    /// not: permitted, configured to watch, and not already polling. Called on
    /// launch and whenever the app becomes active, so a late Accessibility grant
    /// starts watching without a relaunch.
    func refreshAndResume() {
        engine.refreshPermission()
        guard capture.startWatchingOnLaunch else { return }
        guard engine.phase != .needsPermission else { return }
        guard !engine.isPolling else { return }
        engine.startPolling()
    }

    /// Reopen the guided setup flow and re-check the Accessibility grant, so a
    /// permission dropped by a re-signed reinstall can be restored in-app without
    /// editing settings by hand. Existing settings are left untouched.
    func runSetupAgain() {
        onboarding.presentAgain()
        refreshAndResume()
    }

    /// The engine saved a transcript paired with its session's context: hand the
    /// pair to the summarizer. Because the URL and context arrive as one value,
    /// a transcript is never summarized with a later session's context (the
    /// platform-switch desync). The coordinator honors the automatic-on-end
    /// setting, so this is a best-effort call.
    func handleTranscriptSaved(_ saved: SavedTranscript) async {
        summarizer.handleSessionEnd(
            transcriptURL: saved.url,
            context: saved.context
        )
        // Show the newly captured meeting right away, even when automatic
        // summarization is off; its summary status fills in when a run completes.
        await notes.refresh()
    }

    /// Manually summarize the most recently saved transcript, ignoring the
    /// automatic-on-end setting. Uses the context captured at finalize so it
    /// matches the transcript even if a different meeting is now active.
    func summarizeLastTranscript() {
        guard let saved = engine.lastSaved else { return }
        summarizer.summarizeManually(
            transcriptURL: saved.url,
            context: saved.context
        )
    }

    /// Summarize saved transcripts that still lack a summary, once per launch.
    /// Independent of `start()`, since the window's task can run first.
    func backfill() async {
        guard !didBackfill else { return }
        didBackfill = true
        await summarizer.backfill(transcriptsDirectory: engine.transcriptsDirectory)
    }
}
