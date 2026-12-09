import Foundation

/// One captured meeting: fixed identity and start time, established when the
/// session begins.
struct CaptureSession: Equatable, Sendable {
    let platform: MeetingPlatform
    let meetingId: String
    /// Mutable only so a session that began under the fallback can adopt the
    /// meeting's real subject; see `SessionCoordinator.advance`.
    var title: String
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

    /// A new join is inferred when the connected-time elapsed value drops by at
    /// least this many seconds from a substantial prior value. The timer only
    /// decreases on a real reset (a new join), so a large drop is the signal; a
    /// new meeting's first readable value is often tens of seconds to a couple
    /// of minutes, so this keys on the size of the drop rather than a near-zero
    /// landing. Comfortably above parse jitter (a second or two).
    var connectedResetDrop: Int
    /// The connected-time elapsed value must have been at least this large before
    /// a drop counts as a new join, so an early-meeting dip does not split.
    var connectedResetMinPrior: Int

    private(set) var current: CaptureSession?
    private var lastActive: Date?
    /// The last connected-time elapsed value seen for the current session, used
    /// to detect a reset (a large drop from a substantial value) on the next
    /// poll.
    private var lastConnectedElapsed: Int?

    init(
        graceWindow: TimeInterval = 15,
        processRunningGrace: TimeInterval = 90,
        connectedResetDrop: Int = 60,
        connectedResetMinPrior: Int = 120
    ) {
        self.graceWindow = graceWindow
        self.processRunningGrace = processRunningGrace
        self.connectedResetDrop = connectedResetDrop
        self.connectedResetMinPrior = connectedResetMinPrior
    }

    /// True after a manual Stop while the stopped meeting is still tracked: its
    /// polls report `idle` until it ends or a different meeting starts.
    private(set) var ignoringStopped = false

    /// Clear any in-flight session without changing the configured timeouts.
    /// Used when watching is turned off, so turning it back on starts a fresh
    /// session rather than continuing the one that already ended.
    mutating func reset() {
        current = nil
        lastActive = nil
        lastConnectedElapsed = nil
        ignoringStopped = false
    }

    /// A manual Stop: keep tracking the current meeting so its later polls are
    /// recognized as the same meeting, but report them as `idle`. Resetting
    /// instead made the next poll start a new transcript for the same meeting.
    mutating func ignoreCurrent() {
        ignoringStopped = current != nil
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
        let outcome = track(observation, sourceProcessRunning: sourceProcessRunning, now: now)
        guard ignoringStopped else { return outcome }
        switch outcome {
        case .continued, .idle:
            return .idle
        case .switched(_, let started), .started(let started):
            ignoringStopped = false
            return .started(started)
        case .ended:
            // Nothing is open to finalize: the Stop already did that.
            ignoringStopped = false
            return .idle
        }
    }

    private mutating func track(
        _ observation: MeetingObservation?,
        sourceProcessRunning: Bool,
        now: Date
    ) -> Outcome {
        guard let obs = observation else {
            return handleNoMeeting(sourceProcessRunning: sourceProcessRunning, now: now)
        }

        guard var session = current else {
            let started = start(from: obs, at: now)
            return .started(started)
        }

        // A new meeting is detected by any of four signals, so a back-to-back
        // meeting splits even when the id is empty (the common Zoom case):
        //  - the platform changing (the composite source probes Zoom, then
        //    WebEx, then Slack; a different platform answering means the
        //    earlier one returned nothing, so its captions must not land in
        //    the first platform's transcript);
        //  - a different non-empty meeting id;
        //  - a different non-empty (cleaned) title;
        //  - the connected-time elapsed resetting (a decrease beyond tolerance),
        //    which happens on a new join.
        let platformSwitch = session.platform != obs.platform

        let idSwitch = !session.meetingId.isEmpty
            && !obs.meetingId.isEmpty
            && session.meetingId != obs.meetingId

        let newTitle = TitleHygiene.clean(obs.rawTitle)
        let titleSwitch = TitleHygiene.isReal(session.title)
            && TitleHygiene.isReal(newTitle)
            && session.title != newTitle

        let connectedReset: Bool = {
            guard let last = lastConnectedElapsed, let now = obs.connectedElapsed else { return false }
            // The elapsed-since-join timer only decreases on a genuine reset (a
            // new join); it climbs otherwise, and returns nil (not a low value)
            // when momentarily unreadable, so there are no spurious dips. A new
            // join drops it by a large amount from a substantial prior value.
            // Detect that large drop rather than requiring the new value to be
            // near zero: the first readable value after a join is often tens of
            // seconds to a couple of minutes (join animation, timer render
            // delay, poll interval), so a near-zero ceiling wrongly merged
            // back-to-back meetings. The substantial-prior guard keeps
            // early-meeting jitter from splitting.
            return last >= connectedResetMinPrior && (last - now) >= connectedResetDrop
        }()

        if platformSwitch || idSwitch || titleSwitch || connectedReset {
            let ended = session
            let started = start(from: obs, at: now)
            return .switched(ended: ended, started: started)
        }

        lastActive = now
        // A session that began under the fallback (capture started while only a
        // generic title was in the tree, such as WebEx's floating window) takes
        // the first real subject the meeting exposes. Not a switch: same call,
        // same start, same file; only the title it is recorded under improves.
        if !TitleHygiene.isReal(session.title), TitleHygiene.isReal(newTitle) {
            session.title = newTitle
            current = session
        }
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
        // fragmenting into multiple transcripts across a screen share. The
        // process hold is never shorter than the configured grace: the user
        // can raise the grace to 180s, and a screen share must not then end a
        // meeting sooner than a closed app would.
        let timeout = sourceProcessRunning ? max(processRunningGrace, graceWindow) : graceWindow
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
