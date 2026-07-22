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

    private(set) var current: CaptureSession?
    private var lastActive: Date?

    init(graceWindow: TimeInterval = 60, processRunningGrace: TimeInterval = 90) {
        self.graceWindow = graceWindow
        self.processRunningGrace = processRunningGrace
    }

    /// Clear any in-flight session without changing the configured timeouts.
    /// Used when the session is finalized out of band (a manual Stop) so the
    /// next observed meeting starts a fresh session rather than continuing the
    /// one that already ended.
    mutating func reset() {
        current = nil
        lastActive = nil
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

        let isSwitch = !session.meetingId.isEmpty
            && !obs.meetingId.isEmpty
            && session.meetingId != obs.meetingId

        if isSwitch {
            let ended = session
            let started = start(from: obs, at: now)
            return .switched(ended: ended, started: started)
        }

        lastActive = now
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
        return session
    }
}
