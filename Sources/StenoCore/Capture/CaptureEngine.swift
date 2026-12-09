import Foundation
import Observation

/// Orchestrates capture: polls a MeetingSource, advances the session
/// coordinator, accumulates deduplicated transcript lines, and writes them to
/// the session file. Publishes observable state for the shell's capture status
/// presentations.
///
/// The per-poll logic lives in `tick(now:)`, which is pure enough to unit test
/// with a fake source and a temporary store; the timer only calls it.
@MainActor
@Observable
final class CaptureEngine {
    enum Phase: Equatable { case needsPermission, idle, capturing }

    private(set) var phase: Phase
    private(set) var activeSession: CaptureSession?
    private(set) var capturedLineCount = 0
    private(set) var isPolling = false
    private(set) var lastError: String?
    /// The most recently saved transcript paired with the context of the session
    /// that produced it, set atomically at finalize so an observer never sees the
    /// URL without its matching context (or a later session's context). This is
    /// the sound signal for the summarize-on-end trigger.
    private(set) var lastSaved: SavedTranscript?
    /// The most recently saved transcript file, for a "last saved" affordance.
    /// Derived from `lastSaved` so it can never disagree with the paired context.
    var lastSavedURL: URL? { lastSaved?.url }
    /// A short human summary of the last save, for example "Weekly sync (12 lines)".
    private(set) var lastSavedSummary: String?
    /// Called at the end of finalize with the same value written to `lastSaved`.
    /// The app model wires this to the summarization hand-off so it runs for the
    /// whole process lifetime; a view observer would unmount with its window and
    /// silently stop automatic summarization while capture carried on through
    /// the menu bar item.
    var onTranscriptSaved: ((SavedTranscript) -> Void)?
    /// Called at finalize when the session captured no lines and its empty
    /// transcript file was removed, so the Notes list can drop the row it
    /// scanned while the meeting was live.
    var onTranscriptDiscarded: ((URL) -> Void)?

    private let source: MeetingSource
    private let store: TranscriptStore
    private let authorizer: AccessibilityAuthorizing
    private let notifier: CaptureNotifying
    private let pollInterval: TimeInterval
    private let calendar: Calendar

    private var coordinator: SessionCoordinator
    private var accumulator = TranscriptAccumulator()
    private var writer: TranscriptWriter?
    private var pollTask: Task<Void, Never>?

    /// Where transcript files are written, for reveal-in-Finder affordances.
    var transcriptsDirectory: URL { store.directory }

    /// How long a live meeting may show no captions before Steno says so.
    /// Captions usually appear within seconds of someone speaking; a meeting
    /// still silent at this point most likely has them off (2026-12-03: a
    /// two-minute Slack huddle with captions off left no transcript and no hint).
    static let noCaptionsAfter: TimeInterval = 15
    /// True while the active meeting has been live for `noCaptionsAfter` seconds
    /// without one caption line.
    private(set) var captionsMissing = false
    private var warnedNoCaptions = false

    /// The transcript file of the meeting being recorded, or nil between
    /// meetings. The list labels it and the summarizer refuses it, because a
    /// summary of a meeting still in progress is a partial note.
    private(set) var recordingURL: URL?

    init(
        source: MeetingSource,
        store: TranscriptStore,
        authorizer: AccessibilityAuthorizing,
        notifier: CaptureNotifying = SilentCaptureNotifier(),
        graceWindow: TimeInterval = 15,
        pollInterval: TimeInterval = 1.5,
        calendar: Calendar = .current
    ) {
        self.source = source
        self.store = store
        self.authorizer = authorizer
        self.notifier = notifier
        self.pollInterval = pollInterval
        self.calendar = calendar
        self.coordinator = SessionCoordinator(graceWindow: graceWindow)
        self.phase = authorizer.isTrusted ? .idle : .needsPermission
    }

    /// Wire the production dependencies: the composite Accessibility source, the
    /// default capture directory, the system Accessibility authorizer, and the
    /// system notifier.
    static func makeDefault() -> CaptureEngine {
        let dir = TranscriptStore.defaultDirectory()
        return CaptureEngine(
            source: CompositeMeetingSource(),
            store: TranscriptStore(directory: dir),
            authorizer: SystemAccessibilityAuthorizer(),
            notifier: SystemCaptureNotifier()
        )
    }

    // MARK: - Controls

    /// Ask for notification permission (call once when the UI appears).
    func prepareNotifications() { notifier.prepare() }

    func startPolling() {
        guard authorizer.isTrusted else { phase = .needsPermission; return }
        guard pollTask == nil else { return }
        isPolling = true
        if phase == .needsPermission { phase = .idle }
        tick()
        let interval = pollInterval
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                if Task.isCancelled { break }
                guard let self else { break }
                self.tick()
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
        isPolling = false
        // Stopping the watcher is a teardown, not a pause: finalize whatever is
        // open so the status cannot read "Recording" with nothing watching and
        // a later start cannot continue a stale transcript.
        finishCurrentSession()
        // Unlike a Stop, turning watching off forgets the meeting, so turning
        // it back on records the same meeting afresh.
        coordinator.reset()
    }

    /// Ask for Accessibility access. macOS shows its prompt only when Steno has
    /// no entry in the Accessibility list; after an ad-hoc signed rebuild (a new
    /// signature hash) the stale entry stays and the prompt never appears, so the
    /// Accessibility pane is opened as well, where the user can turn Steno on.
    /// A build signed with the stable certificate keeps its grant across rebuilds.
    func requestPermission() {
        authorizer.requestPrompt()
        if !authorizer.isTrusted { authorizer.openSettings() }
    }

    func refreshPermission() {
        if authorizer.isTrusted {
            if phase == .needsPermission { phase = .idle }
        } else {
            phase = .needsPermission
        }
    }

    /// Update the leave and rejoin grace window on the live session coordinator.
    /// Safe during an active session: only the finalize timing changes, so a
    /// meeting in progress is not disturbed.
    func setGraceWindow(_ seconds: TimeInterval) {
        coordinator.graceWindow = seconds
    }

    /// Finish the current session immediately, as if the meeting had ended,
    /// without stopping the watcher. Lets the user close out a session that the
    /// process-running grace is still holding open after a meeting ended, while
    /// Steno keeps watching for the next one. Finalizing here summarizes and
    /// reveals the transcript exactly like a natural end. A meeting still live
    /// is then ignored until it ends or a different meeting starts, so the
    /// next poll does not open a new transcript for it.
    func finishCurrentSession() {
        guard activeSession != nil || coordinator.current != nil else { return }
        finalize()
        coordinator.ignoreCurrent()
        phase = .idle
    }

    // MARK: - Poll cycle (testable)

    func tick(now: Date = Date()) {
        guard authorizer.isTrusted else { phase = .needsPermission; return }
        let observation = source.currentObservation()
        // Only probe the process when there is no observation: if the meeting
        // UI just went unreachable (screen share) while the app is alive, hold
        // the session on the long timeout instead of the short grace window.
        // Ask about the active session's own platform; with no session the
        // answer is moot, and another platform's idle app must not hold anything.
        let running: Bool = {
            guard observation == nil, let platform = coordinator.current?.platform else { return false }
            return source.isCaptureProcessRunning(for: platform)
        }()
        switch coordinator.advance(observation, sourceProcessRunning: running, now: now) {
        case .started(let session):
            beginSession(session, with: observation, now: now)
        case .switched(_, let session):
            finalize()
            beginSession(session, with: observation, now: now)
        case .continued(let session):
            activeSession = session
            phase = .capturing
            ingest(observation, now: now)
            checkCaptions(session, now: now)
        case .ended:
            finalize()
            phase = .idle
        case .idle:
            if coordinator.current == nil {
                activeSession = nil
                phase = .idle
            }
        }
    }

    // MARK: - Internals

    private func beginSession(_ session: CaptureSession, with observation: MeetingObservation?, now: Date) {
        accumulator = TranscriptAccumulator()
        capturedLineCount = 0
        source.resetMeetingState(startedAt: session.startedAt)
        do {
            writer = try store.makeWriter(for: session, calendar: calendar)
            recordingURL = writer?.url
            lastError = nil
        } catch {
            writer = nil
            lastError = "Could not open transcript file: \(error.localizedDescription)"
        }
        activeSession = session
        phase = .capturing
        captionsMissing = false
        warnedNoCaptions = false
        notifier.recordingStarted(title: session.title, platform: session.platform.displayName)
        ingest(observation, now: now)
    }

    /// Flag, and notify once per meeting, a live meeting with no captions yet.
    /// The same moment records the source's diagnostic dump: nothing was read
    /// from any path, and it happens once per meeting rather than every poll.
    private func checkCaptions(_ session: CaptureSession, now: Date) {
        guard accumulator.lines.isEmpty else { captionsMissing = false; return }
        guard now.timeIntervalSince(session.startedAt) >= Self.noCaptionsAfter else { return }
        captionsMissing = true
        if !warnedNoCaptions {
            warnedNoCaptions = true
            notifier.captionsMissing(title: session.title, platform: session.platform.displayName)
            source.dumpDiagnostics(for: session.platform)
        }
    }

    private func ingest(_ observation: MeetingObservation?, now: Date = Date()) {
        // A line stamped by its reader (the WebEx OCR stamps the capture's
        // start) before this session began was read during the previous meeting.
        let startedAt = activeSession?.startedAt ?? .distantPast
        guard let captions = observation?.captions.filter({ ($0.timestamp ?? now) >= startedAt }),
              !captions.isEmpty else { return }
        let changed = accumulator.ingest(visible: captions, now: now)
        guard !changed.isEmpty else { return }
        capturedLineCount = accumulator.lines.count
        do {
            try writer?.rewrite(accumulator.transcriptText)
        } catch {
            lastError = "Could not write transcript: \(error.localizedDescription)"
        }
    }

    private func finalize() {
        if let writer, let session = activeSession, accumulator.lines.count > 0 {
            let count = accumulator.lines.count
            let lineWord = count == 1 ? "line" : "lines"
            // Pair the saved transcript with the context of the session being
            // finalized, set as one value so an observer can never read the URL
            // with a later session's context (the platform-switch desync).
            let saved = SavedTranscript(
                url: writer.url,
                context: MeetingContext(
                    title: session.title,
                    platform: session.platform.displayName,
                    date: session.startedAt
                )
            )
            lastSaved = saved
            lastSavedSummary = "\(session.title) (\(count) \(lineWord))"
            // Persist the captured title beside the transcript so a later
            // summarize or re-summarize can prefer it over an AI title.
            // Best-effort: a failed write never disrupts capture.
            try? TranscriptSidecar(
                title: session.title,
                platform: session.platform.displayName,
                startedAt: session.startedAt,
                duration: accumulator.capturedDuration
            ).write(forTranscript: writer.url)
            notifier.transcriptSaved(title: session.title, lineCount: count, fileURL: writer.url)
            onTranscriptSaved?(saved)
        } else if let writer {
            // A session that captured no caption lines (for example a Slack huddle
            // that exposes no transcript) leaves only the empty file the writer
            // created up front. Remove it so it does not pollute the Notes list or
            // trigger a "too short to summarize" skip on backfill. Best-effort:
            // failure to delete never disrupts capture.
            try? store.removeIfEmpty(writer.url)
            onTranscriptDiscarded?(writer.url)
        }
        writer = nil
        recordingURL = nil
        activeSession = nil
        captionsMissing = false
    }
}
