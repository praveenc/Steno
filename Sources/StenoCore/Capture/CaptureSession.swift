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
    var graceWindow: TimeInterval

    private(set) var current: CaptureSession?
    private var lastActive: Date?

    init(graceWindow: TimeInterval = 60) {
        self.graceWindow = graceWindow
    }

    enum Outcome: Equatable {
        case idle
        case started(CaptureSession)
        case continued(CaptureSession)
        case ended(CaptureSession)
        case switched(ended: CaptureSession, started: CaptureSession)
    }

    mutating func advance(_ observation: MeetingObservation?, now: Date) -> Outcome {
        guard let obs = observation else {
            return handleNoMeeting(now: now)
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

    private mutating func handleNoMeeting(now: Date) -> Outcome {
        guard let session = current, let seen = lastActive else {
            return .idle
        }
        if now.timeIntervalSince(seen) > graceWindow {
            current = nil
            lastActive = nil
            return .ended(session)
        }
        // Within the grace window: keep the session alive, awaiting a rejoin.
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
