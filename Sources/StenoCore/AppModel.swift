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

    /// The currently shown top-level surface. Lifted here from the shell so both
    /// the sidebar and the Settings menu command (declared at the Scene level,
    /// above the view tree) drive one source of truth.
    public var surface: Surface = .notes

    /// The capture state every status presentation reads: the Notes header, the
    /// toolbar indicator, the menu bar panel, and the menu bar icon. Derived once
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
            session: engine.activeSession
        )
    }

    /// The SF Symbol the menu bar icon should show for the current capture state.
    /// Reading it through the observable model keeps the `MenuBarExtra` label
    /// (declared in the app entry point) reactive to capture-state changes.
    public var menuBarSymbol: String { captureState.menuBarSymbol }

    @ObservationIgnored private var didStart = false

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
    }

    /// One-time launch wiring: prepare notifications, apply the configured grace
    /// window, keep it applied on later changes, start or stop watching when the
    /// launch toggle changes, and resume watching now. Idempotent.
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
        refreshAndResume()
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
    func handleTranscriptSaved(_ saved: SavedTranscript?) async {
        guard let saved else { return }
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

    /// Summarize saved transcripts that still lack a summary.
    func backfill() async {
        await summarizer.backfill(transcriptsDirectory: engine.transcriptsDirectory)
    }
}
