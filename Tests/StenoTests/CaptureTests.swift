import Foundation
import Testing
@testable import StenoCore

// MARK: - Test support

/// A scripted MeetingSource for tests: returns each queued observation in turn.
/// `processRunning` answers for every platform unless `runningPlatform` narrows
/// it, which models a single platform's app being open.
final class FakeMeetingSource: MeetingSource {
    private var queue: [MeetingObservation?]
    private let processRunning: Bool
    private let runningPlatform: MeetingPlatform?
    init(
        _ queue: [MeetingObservation?],
        processRunning: Bool = false,
        runningPlatform: MeetingPlatform? = nil
    ) {
        self.queue = queue
        self.processRunning = processRunning
        self.runningPlatform = runningPlatform
    }

    func currentObservation() -> MeetingObservation? {
        queue.isEmpty ? nil : queue.removeFirst()
    }

    func isCaptureProcessRunning(for platform: MeetingPlatform) -> Bool {
        guard processRunning else { return false }
        guard let runningPlatform else { return true }
        return platform == runningPlatform
    }
}

private func utcCalendar() -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}

private func obs(
    _ platform: MeetingPlatform = .zoom,
    id: String = "m-1",
    title: String = "Weekly sync",
    text: String = "",
    connected: Int? = nil
) -> MeetingObservation {
    MeetingObservation(
        platform: platform,
        meetingId: id,
        rawTitle: title,
        transcriptText: text,
        connectedElapsed: connected
    )
}

// MARK: - Title hygiene

@Suite("Title hygiene")
struct TitleHygieneTests {
    @Test("Meaningful titles pass through trimmed")
    func meaningful() {
        #expect(TitleHygiene.clean("  Weekly sync  ") == "Weekly sync")
    }

    @Test("Empty becomes the safe default")
    func empty() {
        #expect(TitleHygiene.clean("   ") == TitleHygiene.fallback)
    }

    @Test("Generic labels become the safe default, case-insensitively")
    func junk() {
        #expect(TitleHygiene.clean("Meeting, selected") == TitleHygiene.fallback)
        #expect(TitleHygiene.clean("SCREEN SHARE PREVIEW") == TitleHygiene.fallback)
        #expect(TitleHygiene.clean("Zoom Meeting") == TitleHygiene.fallback)
    }

    @Test("The WebEx platform-only fallback is treated as generic")
    func webexFallbackIsGeneric() {
        // WebexMeetingSource.readTitle returns the literal "Webex Meeting" when
        // no meaningful window title exists. It is the platform name, not a
        // subject, so it must clean to the fallback and not read as real, the
        // same as Zoom's. This matters doubly for WebEx: the title is its only
        // session-split signal, so a generic-but-persisted title would both
        // mislabel the note and stand in as a split signal it should not.
        for label in ["Webex Meeting", "WebEx Meeting", "webex meeting"] {
            #expect(TitleHygiene.clean(label) == TitleHygiene.fallback)
            #expect(!TitleHygiene.isReal(TitleHygiene.clean(label)))
        }
    }

    @Test("Blockquoted headings shed their leading markers")
    func stripsBlockquoteMarker() {
        #expect(TitleHygiene.stripBlockquoteMarker("> # Title") == "# Title")
        #expect(TitleHygiene.stripBlockquoteMarker(">> ## Nested") == "## Nested")
        #expect(TitleHygiene.stripBlockquoteMarker("# Plain") == "# Plain")
        #expect(TitleHygiene.stripBlockquoteMarker(">no space") == "no space")
    }

    @Test("A Zoom screen-share view tab is generic, selected or not")
    func zoomShareTabIsGeneric() {
        // Zoom labels the share view "<name>'s screen", plus ", selected" when
        // it is the active tab, and truncates long names. It names a view, not
        // the meeting. The selected and truncated forms are from 2026-10
        // sidecars; the unselected, curly, and cased forms are the same label.
        for label in [
            "Kyla Wisniewski's screen, selected",
            "Kyla Wisniewski's screen",
            "Rodolfo Rodriguez...'s screen, selected",
            "Saba Nasserzadeh\u{2019}s screen, selected",
            "  PATRICK STARK'S SCREEN, SELECTED ",
        ] {
            #expect(TitleHygiene.clean(label) == TitleHygiene.fallback, "\(label)")
        }
        // Real subjects with an apostrophe or the word "screen" stay real.
        for title in ["Mohamed Omar's Zoom Meeting", "Screen review", "Kyla's screen designs"] {
            #expect(TitleHygiene.clean(title) == title)
        }
    }
}

// MARK: - Filename

@Suite("Transcript filename")
struct TranscriptFileNameTests {
    private let cal = utcCalendar()
    private let epoch = Date(timeIntervalSinceReferenceDate: 0) // 2001-01-01 00:00:00 UTC

    @Test("Follows the platform_id_timestamp convention")
    func convention() {
        let name = TranscriptFileName.make(platform: .zoom, meetingId: "abc123", start: epoch, calendar: cal)
        #expect(name == "Zoom_abc123_2001-01-01_00-00-00.txt")
    }

    @Test("Empty id becomes unknown")
    func emptyId() {
        let name = TranscriptFileName.make(platform: .slack, meetingId: "", start: epoch, calendar: cal)
        #expect(name == "Slack_unknown_2001-01-01_00-00-00.txt")
    }

    @Test("Hostile characters in the id are sanitized")
    func sanitized() {
        let name = TranscriptFileName.make(platform: .webex, meetingId: "a/b c:d", start: epoch, calendar: cal)
        #expect(name == "WebEx_a-b-c-d_2001-01-01_00-00-00.txt")
    }
}

// MARK: - Transcript accumulation

@Suite("Transcript accumulator")
struct TranscriptAccumulatorTests {
    private func cap(_ speaker: String, _ text: String) -> CapturedLine {
        CapturedLine(speaker: speaker, text: text)
    }

    @Test("First ingest captures every visible line")
    func first() {
        var acc = TranscriptAccumulator()
        let added = acc.ingest(visibleText: "Alice: hi\nBob: hello")
        #expect(added.map(\.text) == ["Alice: hi", "Bob: hello"])
        #expect(acc.lines.map(\.text) == ["Alice: hi", "Bob: hello"])
    }

    @Test("Unchanged visible text appends nothing")
    func unchanged() {
        var acc = TranscriptAccumulator()
        acc.ingest(visibleText: "A\nB\nC")
        let added = acc.ingest(visibleText: "A\nB\nC")
        #expect(added.isEmpty)
        #expect(acc.lines.map(\.text) == ["A", "B", "C"])
    }

    @Test("A scrolling window appends only the new tail")
    func scrolling() {
        var acc = TranscriptAccumulator()
        acc.ingest(visibleText: "A\nB\nC")
        let added = acc.ingest(visibleText: "B\nC\nD")   // A scrolled off, D is new
        #expect(added.map(\.text) == ["D"])
        #expect(acc.lines.map(\.text) == ["A", "B", "C", "D"])
    }

    @Test("A full turnover with no overlap appends all visible lines")
    func turnover() {
        var acc = TranscriptAccumulator()
        acc.ingest(visibleText: "A\nB")
        let added = acc.ingest(visibleText: "D\nE")
        #expect(added.map(\.text) == ["D", "E"])
        #expect(acc.lines.map(\.text) == ["A", "B", "D", "E"])
    }

    @Test("Blank lines are ignored")
    func blanks() {
        var acc = TranscriptAccumulator()
        let added = acc.ingest(visibleText: "A\n\n  \nB")
        #expect(added.map(\.text) == ["A", "B"])
    }

    @Test("A caption growing in place collapses to one line")
    func progressiveGrowth() {
        var acc = TranscriptAccumulator()
        acc.ingest(visible: [cap("Alice", "Can you")])
        acc.ingest(visible: [cap("Alice", "Can you hear")])
        acc.ingest(visible: [cap("Alice", "Can you hear me now")])
        #expect(acc.lines.map(\.text) == ["Can you hear me now"])
    }

    @Test("Interleaved in-place growth across sentences stays clean")
    func interleavedGrowth() {
        var acc = TranscriptAccumulator()
        let s = "Praveen"
        acc.ingest(visible: [cap(s, "Can you hear me")])
        acc.ingest(visible: [cap(s, "Can you hear me? Well, this is a good test")])
        acc.ingest(visible: [
            cap(s, "Can you hear me? Well, this is a good test"),
            cap(s, "And I'm really"),
        ])
        acc.ingest(visible: [
            cap(s, "Can you hear me? Well, this is a good test"),
            cap(s, "And I'm really testing if my Steno app will work"),
        ])
        acc.ingest(visible: [
            cap(s, "And I'm really testing if my Steno app will work"),
            cap(s, "within the meeting"),
        ])
        #expect(acc.lines.map(\.text) == [
            "Can you hear me? Well, this is a good test",
            "And I'm really testing if my Steno app will work",
            "within the meeting",
        ])
    }

    @Test("A shorter re-read of a captured line is ignored")
    func shorterReread() {
        var acc = TranscriptAccumulator()
        acc.ingest(visible: [cap("Bob", "This is the whole sentence")])
        let added = acc.ingest(visible: [cap("Bob", "This is the")])
        #expect(added.isEmpty)
        #expect(acc.lines.map(\.text) == ["This is the whole sentence"])
    }

    @Test("A short utterance may recur once the rolling window rolls past it")
    func recurAfterWindow() {
        var acc = TranscriptAccumulator()
        acc.ingest(visible: [cap("Alice", "Yes")])
        acc.ingest(visible: [cap("Alice", "Yes")])   // still visible, not double counted
        #expect(acc.lines.count == 1)
        for i in 0..<TranscriptAccumulator.keyWindow {
            acc.ingest(visible: [cap("Speaker\(i)", "line number \(i)")])
        }
        acc.ingest(visible: [cap("Alice", "Yes")])   // window has rolled past the first
        #expect(acc.lines.last?.text == "Yes")
        #expect(acc.lines.filter { $0.speaker == "Alice" && $0.text == "Yes" }.count == 2)
    }
}

// MARK: - Session coordinator

@Suite("Session coordinator")
struct SessionCoordinatorTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)

    @Test("Starts a session on the first active observation")
    func starts() {
        var coord = SessionCoordinator(graceWindow: 90)
        let outcome = coord.advance(obs(id: "m-1", title: "Weekly sync"), now: t0)
        guard case let .started(session) = outcome else {
            Issue.record("expected .started, got \(outcome)")
            return
        }
        #expect(session.meetingId == "m-1")
        #expect(session.title == "Weekly sync")
        #expect(coord.current == session)
    }

    @Test("Continues while the same meeting id is observed")
    func continues() {
        var coord = SessionCoordinator()
        _ = coord.advance(obs(id: "m-1"), now: t0)
        let outcome = coord.advance(obs(id: "m-1"), now: t0.addingTimeInterval(2))
        #expect({ if case .continued = outcome { return true } else { return false } }())
    }

    @Test("An empty id is a continuation, never a switch")
    func emptyIdContinues() {
        var coord = SessionCoordinator()
        _ = coord.advance(obs(id: "m-1"), now: t0)
        let outcome = coord.advance(obs(id: ""), now: t0.addingTimeInterval(2))
        #expect({ if case .continued = outcome { return true } else { return false } }())
        #expect(coord.current?.meetingId == "m-1")
    }

    @Test("A different non-empty id switches sessions")
    func switches() {
        var coord = SessionCoordinator()
        _ = coord.advance(obs(id: "m-1"), now: t0)
        let outcome = coord.advance(obs(id: "m-2", title: "Other call"), now: t0.addingTimeInterval(5))
        guard case let .switched(ended, started) = outcome else {
            Issue.record("expected .switched, got \(outcome)")
            return
        }
        #expect(ended.meetingId == "m-1")
        #expect(started.meetingId == "m-2")
        #expect(coord.current == started)
    }

    @Test("A brief leave and rejoin within grace stays one session")
    func rejoinWithinGrace() {
        var coord = SessionCoordinator(graceWindow: 90)
        let started = coord.advance(obs(id: "m-1"), now: t0)
        guard case let .started(session) = started else { Issue.record("no start"); return }

        let gap = coord.advance(nil, now: t0.addingTimeInterval(30))
        #expect(gap == .idle)
        #expect(coord.current == session)   // preserved during grace

        let back = coord.advance(obs(id: "m-1"), now: t0.addingTimeInterval(40))
        #expect({ if case .continued = back { return true } else { return false } }())
        #expect(coord.current == session)
    }

    @Test("No meeting past the grace window ends the session")
    func endsAfterGrace() {
        var coord = SessionCoordinator(graceWindow: 90)
        let started = coord.advance(obs(id: "m-1"), now: t0)
        guard case let .started(session) = started else { Issue.record("no start"); return }

        let outcome = coord.advance(nil, now: t0.addingTimeInterval(91))
        #expect(outcome == .ended(session))
        #expect(coord.current == nil)
    }

    @Test("A running source process holds the session past the grace window")
    func processRunningHoldsPastGrace() {
        var coord = SessionCoordinator(graceWindow: 90, processRunningGrace: 600)
        let started = coord.advance(obs(id: "m-1"), now: t0)
        guard case let .started(session) = started else { Issue.record("no start"); return }

        // Well past the 90s grace window, but the app is still running (screen
        // share): the session must be held, not finalized.
        let outcome = coord.advance(nil, sourceProcessRunning: true, now: t0.addingTimeInterval(200))
        #expect(outcome == .idle)
        #expect(coord.current == session)
    }

    @Test("A running source process still finalizes after the long timeout")
    func processRunningFinalizesEventually() {
        var coord = SessionCoordinator(graceWindow: 90, processRunningGrace: 600)
        let started = coord.advance(obs(id: "m-1"), now: t0)
        guard case let .started(session) = started else { Issue.record("no start"); return }

        let outcome = coord.advance(nil, sourceProcessRunning: true, now: t0.addingTimeInterval(601))
        #expect(outcome == .ended(session))
        #expect(coord.current == nil)
    }

    @Test("The default process-running grace finalizes within about 90 seconds")
    func defaultProcessRunningGraceIsShort() {
        // No explicit processRunningGrace: exercise the shipped default so a
        // regression back to a ten minute hold is caught.
        var coord = SessionCoordinator(graceWindow: 30)
        let started = coord.advance(obs(id: "m-1"), now: t0)
        guard case let .started(session) = started else { Issue.record("no start"); return }

        // Just inside the default grace: still held while the app runs.
        let held = coord.advance(nil, sourceProcessRunning: true, now: t0.addingTimeInterval(89))
        #expect(held == .idle)
        #expect(coord.current == session)

        // Past the default grace with the app still running: a truly ended
        // meeting finalizes instead of lingering.
        let ended = coord.advance(nil, sourceProcessRunning: true, now: t0.addingTimeInterval(91))
        #expect(ended == .ended(session))
        #expect(coord.current == nil)
    }

    @Test("The process-running hold is never shorter than the configured grace")
    func processGraceNeverUndercutsGrace() {
        // The user can raise the grace to 180s (the Settings maximum). With the
        // built-in 90s process hold that used to mean a screen share ended a
        // meeting sooner than a closed app would.
        var coord = SessionCoordinator(graceWindow: 180)
        let started = coord.advance(obs(id: "m-1"), now: t0)
        guard case let .started(session) = started else { Issue.record("no start"); return }

        let held = coord.advance(nil, sourceProcessRunning: true, now: t0.addingTimeInterval(120))
        #expect(held == .idle)
        #expect(coord.current == session)

        let ended = coord.advance(nil, sourceProcessRunning: true, now: t0.addingTimeInterval(181))
        #expect(ended == .ended(session))
    }

    @Test("A different platform is an unconditional switch")
    func platformChangeSwitches() {
        // A WebEx meeting starting right after a Zoom meeting, both with empty
        // ids and the same generic title: id and title give no signal, and
        // neither carries a timer here. The platform alone must split, or the
        // WebEx captions land in the Zoom transcript.
        var coord = SessionCoordinator(graceWindow: 90)
        let started = coord.advance(obs(.zoom, id: "", title: "Untitled meeting"), now: t0)
        guard case let .started(zoom) = started else { Issue.record("no start"); return }

        let outcome = coord.advance(obs(.webex, id: "", title: "Untitled meeting"), now: t0.addingTimeInterval(5))
        guard case let .switched(ended, began) = outcome else {
            Issue.record("expected .switched on a platform change, got \(outcome)")
            return
        }
        #expect(ended == zoom)
        #expect(began.platform == .webex)
    }

    @Test("A connected-time drop of exactly the threshold splits; one second less does not")
    func connectedDropBoundary() {
        // The documented rule is "at least 60 seconds". A strict comparison
        // silently exempted the exact boundary.
        var exact = SessionCoordinator(graceWindow: 90)
        _ = exact.advance(obs(id: "", connected: 200), now: t0)
        let atThreshold = exact.advance(obs(id: "", connected: 140), now: t0.addingTimeInterval(2))
        #expect({ if case .switched = atThreshold { return true } else { return false } }())

        var under = SessionCoordinator(graceWindow: 90)
        _ = under.advance(obs(id: "", connected: 200), now: t0)
        let justUnder = under.advance(obs(id: "", connected: 141), now: t0.addingTimeInterval(2))
        #expect({ if case .continued = justUnder { return true } else { return false } }())
    }

    @Test("reset clears the in-flight session but keeps the timeouts")
    func resetClearsSession() {
        var coord = SessionCoordinator(graceWindow: 30)
        _ = coord.advance(obs(id: "m-1"), now: t0)
        #expect(coord.current != nil)
        coord.reset()
        #expect(coord.current == nil)
        // A fresh observation starts a new session rather than continuing.
        let outcome = coord.advance(obs(id: "m-1"), now: t0.addingTimeInterval(5))
        #expect({ if case .started = outcome { return true } else { return false } }())
    }

    @Test("Idle when there is no meeting and no session")
    func idle() {
        var coord = SessionCoordinator()
        #expect(coord.advance(nil, now: t0) == .idle)
    }

    // MARK: - Back-to-back meetings (empty id) split by connected-time and title

    @Test("A connected-time reset with empty ids switches, splitting back-to-back meetings")
    func connectedTimeResetSwitches() {
        // The reported bug: two Zoom meetings back-to-back with empty ids and a
        // gap far shorter than the grace window. The elapsed-since-join timer
        // resets from a large value toward zero on the new join, which is the
        // only cross-meeting boundary signal when the id is empty.
        var coord = SessionCoordinator(graceWindow: 90)
        _ = coord.advance(obs(id: "", title: "Untitled meeting", connected: 3600), now: t0)
        // A few seconds later the first meeting is still going.
        let cont = coord.advance(obs(id: "", title: "Untitled meeting", connected: 3603), now: t0.addingTimeInterval(3))
        #expect({ if case .continued = cont { return true } else { return false } }())
        // The user jumps to a new meeting: the timer resets to near zero.
        let outcome = coord.advance(obs(id: "", title: "Untitled meeting", connected: 2), now: t0.addingTimeInterval(9))
        guard case let .switched(ended, started) = outcome else {
            Issue.record("expected .switched on connected-time reset, got \(outcome)")
            return
        }
        #expect(ended.startedAt == t0)
        #expect(started.startedAt == t0.addingTimeInterval(9))
        #expect(coord.current == started)
    }

    @Test("Normal connected-time advancement never splits a single meeting")
    func connectedTimeAdvanceContinues() {
        var coord = SessionCoordinator(graceWindow: 90)
        _ = coord.advance(obs(id: "", connected: 100), now: t0)
        let a = coord.advance(obs(id: "", connected: 102), now: t0.addingTimeInterval(2))
        let b = coord.advance(obs(id: "", connected: 104), now: t0.addingTimeInterval(4))
        #expect({ if case .continued = a { return true } else { return false } }())
        #expect({ if case .continued = b { return true } else { return false } }())
    }

    @Test("A tiny connected-time dip within tolerance is not a switch")
    func connectedTimeJitterContinues() {
        // Parse jitter or a one-second rounding wobble is far below the
        // large-drop threshold and must not fragment a meeting; only a real
        // reset (a large drop from a substantial value) counts.
        var coord = SessionCoordinator(graceWindow: 90)
        _ = coord.advance(obs(id: "", connected: 200), now: t0)
        let outcome = coord.advance(obs(id: "", connected: 199), now: t0.addingTimeInterval(2))
        #expect({ if case .continued = outcome { return true } else { return false } }())
    }

    @Test("A mid-meeting Zoom reconnect keeps counting and does not switch")
    func connectedTimeReconnectContinues() {
        // A Zoom reconnect keeps the elapsed-since-join timer running from the
        // original join, so it never dips: it only advances. The timer drops
        // only on a genuine reset (a new join), so a reconnect is just normal
        // advancement and must not split.
        var coord = SessionCoordinator(graceWindow: 90)
        _ = coord.advance(obs(id: "", connected: 1800), now: t0)          // 30 min in
        let outcome = coord.advance(obs(id: "", connected: 1830), now: t0.addingTimeInterval(30)) // still climbing
        #expect({ if case .continued = outcome { return true } else { return false } }())
    }

    @Test("A back-to-back join first seen after 90s of elapsed still switches")
    func connectedTimeLatentJoinSwitches() {
        // The reported merge: two back-to-back meetings both untitled with empty
        // ids, the first ran ~58 minutes with the connected timer readable
        // throughout a screen share. The new meeting's FIRST readable connected
        // value is not near zero (join animation, timer render delay, and the
        // ~1.5s poll all push it up), so a strict near-zero ceiling wrongly
        // merged the two. A large drop from a substantial prior value is the
        // reset signal, regardless of the exact new value.
        var coord = SessionCoordinator(graceWindow: 90)
        _ = coord.advance(obs(id: "", title: "Untitled meeting", connected: 3480), now: t0) // 58 min in
        let outcome = coord.advance(obs(id: "", title: "Untitled meeting", connected: 90), now: t0.addingTimeInterval(6))
        guard case let .switched(ended, started) = outcome else {
            Issue.record("expected .switched on a large connected-time drop, got \(outcome)")
            return
        }
        #expect(ended.startedAt == t0)
        #expect(started.startedAt == t0.addingTimeInterval(6))
    }

    @Test("A reset to near zero from a small prior value is not a switch")
    func connectedTimeSmallPriorNoSwitch() {
        // Early in a meeting the counter is small; a dip to zero from a small
        // value is ambiguous and must not split. A real back-to-back reset comes
        // from a substantial prior value.
        var coord = SessionCoordinator(graceWindow: 90)
        _ = coord.advance(obs(id: "", connected: 40), now: t0)
        let outcome = coord.advance(obs(id: "", connected: 1), now: t0.addingTimeInterval(2))
        #expect({ if case .continued = outcome { return true } else { return false } }())
    }

    @Test("A missing connected value on either side does not switch")
    func connectedTimeMissingContinues() {
        var coord = SessionCoordinator(graceWindow: 90)
        _ = coord.advance(obs(id: "", connected: 3600), now: t0)
        // Timer momentarily unavailable, then back low: without a comparable
        // pair on consecutive observations, no reset is inferred.
        let gap = coord.advance(obs(id: "", connected: nil), now: t0.addingTimeInterval(2))
        #expect({ if case .continued = gap { return true } else { return false } }())
    }

    @Test("A different non-empty title switches, even with empty ids")
    func titleChangeSwitches() {
        var coord = SessionCoordinator(graceWindow: 90)
        _ = coord.advance(obs(id: "", title: "Weekly sync"), now: t0)
        let outcome = coord.advance(obs(id: "", title: "Design review"), now: t0.addingTimeInterval(5))
        guard case let .switched(ended, started) = outcome else {
            Issue.record("expected .switched on title change, got \(outcome)")
            return
        }
        #expect(ended.title == "Weekly sync")
        #expect(started.title == "Design review")
    }

    @Test("A title dropping to empty or generic is a continuation, not a switch")
    func titleToEmptyContinues() {
        var coord = SessionCoordinator(graceWindow: 90)
        _ = coord.advance(obs(id: "", title: "Weekly sync"), now: t0)
        // Title momentarily unreadable (cleans to the fallback): keep the session.
        let outcome = coord.advance(obs(id: "", title: ""), now: t0.addingTimeInterval(3))
        #expect({ if case .continued = outcome { return true } else { return false } }())
        #expect(coord.current?.title == "Weekly sync")
    }

    @Test("Same-titled back-to-back WebEx meetings split on the Call duration reset")
    func webexCallDurationSplits() {
        // WebEx has no meeting id, so without the timer two meetings in the same
        // recurring series (same title) would merge. With the Call duration read
        // as connectedElapsed, the large drop on the second join splits them.
        var coord = SessionCoordinator(graceWindow: 90)
        _ = coord.advance(obs(.webex, id: "", title: "Team sync", connected: 60), now: t0)
        _ = coord.advance(obs(.webex, id: "", title: "Team sync", connected: 900), now: t0.addingTimeInterval(840))
        let outcome = coord.advance(obs(.webex, id: "", title: "Team sync", connected: 30), now: t0.addingTimeInterval(900))
        guard case .switched(let ended, let started) = outcome else {
            Issue.record("expected .switched, got \(outcome)")
            return
        }
        #expect(ended.title == "Team sync")
        #expect(started.title == "Team sync")
        #expect(ended.startedAt != started.startedAt)
    }

    @Test("A WebEx call moving between its main and floating windows stays one session")
    func webexWindowSwapDoesNotSplit() {
        // The 2026-10-02 field failure: one call (Call duration climbing the
        // whole time) became four transcripts because WebEx alternates the
        // meeting between its subject-titled main window and its multitasking
        // floating window, and the chrome title was taken as a real subject.
        let subject = "AWS: FS - Bedrock sync"
        let chrome = "Webex multitasking floating window"
        let sequence: [(title: String, elapsed: Int)] = [
            (subject, 840), (chrome, 870), (subject, 1020), (chrome, 1100),
            (chrome, 1380), (subject, 1410), (chrome, 1500)
        ]
        var coord = SessionCoordinator(graceWindow: 30)
        var outcomes: [SessionCoordinator.Outcome] = []
        for (i, step) in sequence.enumerated() {
            outcomes.append(coord.advance(
                obs(.webex, id: "", title: step.title, connected: step.elapsed),
                now: t0.addingTimeInterval(Double(i) * 2)
            ))
        }
        guard case .started(let first) = outcomes[0] else {
            Issue.record("expected the first poll to start a session, got \(outcomes[0])")
            return
        }
        #expect(first.title == subject)
        for (i, outcome) in outcomes.enumerated().dropFirst() {
            guard case .continued(let session) = outcome else {
                Issue.record("poll \(i) (\(sequence[i].title)) should continue, got \(outcome)")
                continue
            }
            // The chrome title never replaces the meeting's own subject.
            #expect(session.title == subject)
        }
    }

    @Test("A session that began in the floating window adopts the meeting subject")
    func fallbackTitledSessionAdoptsSubject() {
        // Capture can begin while only the floating window is in the tree. The
        // chrome title is generic, so the session starts under the fallback,
        // and takes the subject the moment the main window exposes it, without
        // a split and without moving the start.
        var coord = SessionCoordinator(graceWindow: 30)
        let started = coord.advance(
            obs(.webex, id: "", title: "Webex multitasking floating window", connected: 30), now: t0)
        guard case .started(let session) = started else {
            Issue.record("expected a start, got \(started)")
            return
        }
        #expect(session.title == TitleHygiene.fallback)

        let next = coord.advance(
            obs(.webex, id: "", title: "AWS: FS - Bedrock sync", connected: 32), now: t0.addingTimeInterval(2))
        guard case .continued(let adopted) = next else {
            Issue.record("expected the subject to be adopted in place, got \(next)")
            return
        }
        #expect(adopted.title == "AWS: FS - Bedrock sync")
        #expect(adopted.startedAt == session.startedAt)
        #expect(coord.current?.title == "AWS: FS - Bedrock sync")
    }

    @Test("A real-titled session still switches on a different real title")
    func adoptionDoesNotMaskARealSwitch() {
        // Adoption replaces only the fallback; two real subjects remain the
        // title-switch signal they always were.
        var coord = SessionCoordinator(graceWindow: 30)
        _ = coord.advance(obs(.webex, id: "", title: "Weekly sync"), now: t0)
        let outcome = coord.advance(obs(.webex, id: "", title: "Design review"), now: t0.addingTimeInterval(2))
        #expect({ if case .switched = outcome { return true } else { return false } }())
    }

    @Test("A Zoom screen share alternating the title with its view tab stays one session")
    func zoomShareTabDoesNotSplit() {
        // The 2026-10-27 field failure: one FS SBR call became 24 transcripts.
        // While Kyla shared, the reader returned either the topic or Zoom's
        // share-view tab, and each flip between them was a title switch. That
        // meeting's countdown parsed to 0 on every poll, so the replay carries
        // 0 and no timer reset can help or hurt.
        let topic = "FS SBR"
        let tab = "Kyla Wisniewski's screen, selected"
        let sequence = [topic, topic, tab, tab, topic, tab, topic, topic, tab]
        var coord = SessionCoordinator(graceWindow: 30)
        var outcomes: [SessionCoordinator.Outcome] = []
        for (i, title) in sequence.enumerated() {
            outcomes.append(coord.advance(
                obs(id: "", title: title, connected: 0),
                now: t0.addingTimeInterval(Double(i) * 2)
            ))
        }
        guard case .started(let first) = outcomes[0] else {
            Issue.record("expected the first poll to start a session, got \(outcomes[0])")
            return
        }
        #expect(first.title == topic)
        for (i, outcome) in outcomes.enumerated().dropFirst() {
            guard case .continued(let session) = outcome else {
                Issue.record("poll \(i) (\(sequence[i])) should continue, got \(outcome)")
                continue
            }
            #expect(session.title == topic)
        }
    }

    @Test("A Zoom capture that begins mid-share adopts the topic")
    func zoomMidShareStartAdoptsTopic() {
        var coord = SessionCoordinator(graceWindow: 30)
        let started = coord.advance(
            obs(id: "", title: "Kyla Wisniewski's screen, selected", connected: 0), now: t0)
        guard case .started(let session) = started else {
            Issue.record("expected a start, got \(started)")
            return
        }
        #expect(session.title == TitleHygiene.fallback)

        let next = coord.advance(obs(id: "", title: "FS SBR", connected: 0), now: t0.addingTimeInterval(2))
        guard case .continued(let adopted) = next else {
            Issue.record("expected the topic to be adopted in place, got \(next)")
            return
        }
        #expect(adopted.title == "FS SBR")
        #expect(adopted.startedAt == session.startedAt)
    }
}

// MARK: - End to end through the fake source

@Suite("Capture flow (fake source)")
struct CaptureFlowTests {
    @Test("A scripted meeting produces a session and an ordered transcript")
    func scriptedFlow() {
        let source = FakeMeetingSource([
            obs(id: "m-9", title: "Design review", text: "A\nB"),
            obs(id: "m-9", title: "Design review", text: "B\nC"),
            obs(id: "m-9", title: "Design review", text: "C\nD"),
            nil
        ])
        var coord = SessionCoordinator(graceWindow: 90)
        var acc = TranscriptAccumulator()
        let base = Date(timeIntervalSinceReferenceDate: 2_000_000)
        var ended: CaptureSession?

        for i in 0..<4 {
            let now = base.addingTimeInterval(Double(i) * 2)
            let observation = source.currentObservation()
            let outcome = coord.advance(observation, now: now)
            if let observation { acc.ingest(visibleText: renderTranscript(observation.captions)) }
            if case let .ended(session) = outcome { ended = session }
        }

        // The transcript reconstructs in order despite the scrolling window.
        #expect(acc.lines.map(\.text) == ["A", "B", "C", "D"])
        // The session ends once observations stop past the grace window is not
        // reached here (only one nil), so it should still be active.
        #expect(ended == nil)
        #expect(coord.current?.title == "Design review")
    }
}
