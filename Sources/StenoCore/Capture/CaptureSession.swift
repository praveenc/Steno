import Foundation

/// One captured meeting: fixed identity and start time, established when the
/// session begins.
struct CaptureSession: Equatable, Sendable {
    let platform: MeetingPlatform
    let meetingId: String
    let title: String
    let startedAt: Date

    func fileName(calendar: Calendar = .current) -> String {
        TranscriptFileName.make(
            platform: platform,
            meetingId: meetingId,
            start: startedAt,
            calendar: calendar
        )
    }
}

/// A finalized transcript paired with the context of the session that produced
/// it. Emitted as one value by the capture engine so the summarize-on-end
/// trigger receives the transcript URL and its meeting context together and can
/// never pair a transcript with a later session's context.
struct SavedTranscript: Equatable, Sendable {
    let url: URL
    let context: MeetingContext
}

/// Pure state machine that turns a stream of observations over time into
/// session start, continue, end, and switch decisions.
///
/// Rules:
/// - A session starts when a meeting becomes active.
/// - It ends when no meeting is observed for longer than the grace window, so a
///   brief leave-then-rejoin of the same meeting continues one session.
/// - A different, non-empty meeting id ends the current session and starts a new
///   one. An empty id is always treated as a continuation, never a switch.
struct SessionCoordinator {
    /// Timeout used when the capture source process is GONE (fully quit): a
    /// short window so a truly ended meeting finalizes promptly. This is also
    /// the user-facing "grace window" exposed in Settings.
    var graceWindow: TimeInterval
    /// Timeout used when the capture source process is still RUNNING but its
    /// meeting UI is unreachable. Kept short: a genuine screen share now holds
    /// the session on the active path (Zoom reports connected time even while
    /// its window and caption table are out of AX reach), so this only needs to
    /// bridge a brief AX dropout. A truly ended meeting, where connected time is
    /// also gone, finalizes within about a minute and a half rather than lingering.
    var processRunningGrace: TimeInterval

    /// A new join is inferred only when the connected-time elapsed value resets
    /// to at most this many seconds (near zero) from a substantial prior value.
    /// A near-zero floor plus a substantial prior (below) separates a real
    /// back-to-back meeting from a mid-meeting reconnect dip or early jitter, so
    /// a single meeting is never split.
    var connectedResetFloor: Int
    /// The connected-time elapsed value must have been at least this large before
    /// a reset counts as a new join, so an early-meeting dip does not split.
    var connectedResetMinPrior: Int

    private(set) var current: CaptureSession?
    private var lastActive: Date?
    /// The last connected-time elapsed value seen for the current session, used
    /// to detect a reset (a drop to near zero from a substantial value) on the
    /// next poll.
    private var lastConnectedElapsed: Int?

    init(
        graceWindow: TimeInterval = 60,
        processRunningGrace: TimeInterval = 90,
        connectedResetFloor: Int = 30,
        connectedResetMinPrior: Int = 120
    ) {
        self.graceWindow = graceWindow
        self.processRunningGrace = processRunningGrace
        self.connectedResetFloor = connectedResetFloor
        self.connectedResetMinPrior = connectedResetMinPrior
    }

    /// Clear any in-flight session without changing the configured timeouts.
    /// Used when the session is finalized out of band (a manual Stop) so the
    /// next observed meeting starts a fresh session rather than continuing the
    /// one that already ended.
    mutating func reset() {
        current = nil
        lastActive = nil
        lastConnectedElapsed = nil
    }

    enum Outcome: Equatable {
        case idle
        case started(CaptureSession)
        case continued(CaptureSession)
        case ended(CaptureSession)
        case switched(ended: CaptureSession, started: CaptureSession)
    }

    mutating func advance(
        _ observation: MeetingObservation?,
        sourceProcessRunning: Bool = false,
        now: Date
    ) -> Outcome {
        guard let obs = observation else {
            return handleNoMeeting(sourceProcessRunning: sourceProcessRunning, now: now)
        }

        guard let session = current else {
            let started = start(from: obs, at: now)
            return .started(started)
        }

        // A new meeting is detected by any of three signals, so a back-to-back
        // meeting splits even when the id is empty (the common Zoom case):
        //  - a different non-empty meeting id;
        //  - a different non-empty (cleaned) title;
        //  - the connected-time elapsed resetting (a decrease beyond tolerance),
        //    which happens on a new join.
        let idSwitch = !session.meetingId.isEmpty
            && !obs.meetingId.isEmpty
            && session.meetingId != obs.meetingId

        let newTitle = TitleHygiene.clean(obs.rawTitle)
        let titleSwitch = TitleHygiene.isReal(session.title)
            && TitleHygiene.isReal(newTitle)
            && session.title != newTitle

        let connectedReset: Bool = {
            guard let last = lastConnectedElapsed, let now = obs.connectedElapsed else { return false }
            // A new join resets the elapsed-since-join timer to near zero from a
            // substantial value. Require both: the new value is near zero AND the
            // previous value was substantial. This distinguishes a real
            // back-to-back meeting from a mid-meeting reconnect (which can dip the
            // counter but not to zero) and from early-meeting jitter (small prior
            // value), so a single meeting is never split.
            return now <= connectedResetFloor && last >= connectedResetMinPrior
        }()

        if idSwitch || titleSwitch || connectedReset {
            let ended = session
            let started = start(from: obs, at: now)
            return .switched(ended: ended, started: started)
        }

        lastActive = now
        // Track the latest connected value so the next poll can spot a reset.
        // Only overwrite when a value is present, so a momentary gap in the
        // timer does not lose the reference point.
        if let elapsed = obs.connectedElapsed { lastConnectedElapsed = elapsed }
        return .continued(session)
    }

    private mutating func handleNoMeeting(sourceProcessRunning: Bool, now: Date) -> Outcome {
        guard let session = current, let seen = lastActive else {
            return .idle
        }
        // While the source process is still running the meeting UI may just be
        // unreachable (screen share, minimized), so hold far longer than when
        // the process is gone. This is what keeps a live meeting from
        // fragmenting into multiple transcripts across a screen share.
        let timeout = sourceProcessRunning ? processRunningGrace : graceWindow
        if now.timeIntervalSince(seen) > timeout {
            current = nil
            lastActive = nil
            lastConnectedElapsed = nil
            return .ended(session)
        }
        // Within the timeout: keep the session alive, awaiting a rejoin.
        return .idle
    }

    private mutating func start(from obs: MeetingObservation, at now: Date) -> CaptureSession {
        let session = CaptureSession(
            platform: obs.platform,
            meetingId: obs.meetingId,
            title: TitleHygiene.clean(obs.rawTitle),
            startedAt: now
        )
        current = session
        lastActive = now
        lastConnectedElapsed = obs.connectedElapsed
        return session
    }
}
