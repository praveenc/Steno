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
final class AppModel {
    let engine: CaptureEngine
    let summarizer: SummarizationCoordinator
    let capture: CaptureSettingsModel
    let summarization: SummarizationSettingsModel
    let onboarding: OnboardingModel
    let notes: NotesBrowserModel

    /// Context for the in-progress session, captured while it is active so it is
    /// available when the saved-transcript signal arrives.
    @ObservationIgnored private var pendingContext: MeetingContext?
    @ObservationIgnored private var didStart = false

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

    /// Note the active session so a later summarize request has its context.
    func noteActiveSession(_ session: CaptureSession?) {
        guard let session else { return }
        pendingContext = MeetingContext(
            title: session.title,
            platform: session.platform.displayName,
            date: session.startedAt
        )
    }

    /// The engine saved a transcript: hand it to the summarizer. The coordinator
    /// itself honors the automatic-on-end setting, so this is a best-effort call.
    func handleTranscriptSaved(_ url: URL?) {
        guard let url else { return }
        summarizer.handleSessionEnd(
            transcriptURL: url,
            context: pendingContext ?? .fromTranscript(url)
        )
        // Show the newly captured meeting right away, even when automatic
        // summarization is off; its summary status fills in when a run completes.
        notes.refresh()
    }

    /// Manually summarize the most recently saved transcript, ignoring the
    /// automatic-on-end setting.
    func summarizeLastTranscript() {
        guard let url = engine.lastSavedURL else { return }
        summarizer.summarizeManually(
            transcriptURL: url,
            context: pendingContext ?? .fromTranscript(url)
        )
    }

    /// Summarize saved transcripts that still lack a summary.
    func backfill() async {
        await summarizer.backfill(transcriptsDirectory: engine.transcriptsDirectory)
    }
}
