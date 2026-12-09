import Foundation
import Testing
@testable import StenoCore

// MARK: - Test support

/// Authorizer fakes so engine logic can be tested without the real AX permission.
struct AlwaysTrustedAuthorizer: AccessibilityAuthorizing {
    var isTrusted: Bool { true }
    func requestPrompt() {}
    func openSettings() {}
}

struct AlwaysUntrustedAuthorizer: AccessibilityAuthorizing {
    var isTrusted: Bool { false }
    func requestPrompt() {}
    func openSettings() {}
}

/// Records capture lifecycle callbacks so tests can assert on them.
final class SpyNotifier: CaptureNotifying, @unchecked Sendable {
    private(set) var prepared = 0
    private(set) var started: [String] = []
    private(set) var saved: [(title: String, count: Int)] = []

    func prepare() { prepared += 1 }
    func recordingStarted(title: String, platform: String) { started.append(title) }
    func transcriptSaved(title: String, lineCount: Int, fileURL: URL) {
        saved.append((title: title, count: lineCount))
    }
    func captionsMissing(title: String, platform: String) {}
}

private func makeObs(
    id: String = "m-1",
    title: String = "Weekly sync",
    text: String = "",
    connected: Int? = nil
) -> MeetingObservation {
    MeetingObservation(
        platform: .zoom,
        meetingId: id,
        rawTitle: title,
        transcriptText: text,
        connectedElapsed: connected
    )
}

/// A unique, empty temporary directory for a single test's transcript files.
private func tempDir() -> URL {
    let dir = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("StenoTests-\(UUID().uuidString)", isDirectory: true)
    return dir
}

// MARK: - Transcript writer

@Suite("Transcript writer")
struct TranscriptWriterTests {
    @Test("The store creates the session file up front, empty")
    func createsEmptyFile() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = TranscriptStore(directory: dir)
        let session = CaptureSession(
            platform: .slack,
            meetingId: "x",
            title: "Standup",
            startedAt: Date(timeIntervalSinceReferenceDate: 0)
        )
        let writer = try store.makeWriter(for: session)
        let text = try String(contentsOf: writer.url, encoding: .utf8)
        #expect(text.isEmpty)
    }

    @Test("Rewrite replaces the whole file and truncates leftover content")
    func rewriteTruncates() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = TranscriptStore(directory: dir)
        let session = CaptureSession(
            platform: .webex,
            meetingId: "rw",
            title: "Roadmap",
            startedAt: Date(timeIntervalSinceReferenceDate: 0)
        )
        let writer = try store.makeWriter(for: session)
        try writer.rewrite("A: one\nB: two\nC: three")
        try writer.rewrite("A: one\nB: two")

        let text = try String(contentsOf: writer.url, encoding: .utf8)
        #expect(text == "A: one\nB: two\n")
    }

    @Test("A rewrite to shorter content leaves no stale remainder")
    func rewriteToShorterLeavesNoTail() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = TranscriptStore(directory: dir)
        let session = CaptureSession(
            platform: .zoom, meetingId: "s", title: "Sync",
            startedAt: Date(timeIntervalSinceReferenceDate: 0)
        )
        let writer = try store.makeWriter(for: session)
        try writer.rewrite(String(repeating: "long line of caption text\n", count: 50))
        try writer.rewrite("short")
        let text = try String(contentsOf: writer.url, encoding: .utf8)
        #expect(text == "short\n")
    }

    @Test("Repeated rewrites round-trip to the final state")
    func repeatedRewrites() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = TranscriptStore(directory: dir)
        let session = CaptureSession(
            platform: .slack, meetingId: "r", title: "Huddle",
            startedAt: Date(timeIntervalSinceReferenceDate: 0)
        )
        let writer = try store.makeWriter(for: session)
        for i in 1...5 { try writer.rewrite((1...i).map { "line \($0)" }.joined(separator: "\n")) }
        let text = try String(contentsOf: writer.url, encoding: .utf8)
        #expect(text == "line 1\nline 2\nline 3\nline 4\nline 5\n")
    }

    @Test("An empty rewrite yields an empty file")
    func emptyRewrite() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = TranscriptStore(directory: dir)
        let session = CaptureSession(
            platform: .zoom, meetingId: "e", title: "Empty",
            startedAt: Date(timeIntervalSinceReferenceDate: 0)
        )
        let writer = try store.makeWriter(for: session)
        try writer.rewrite("A: one\nB: two")
        try writer.rewrite("")
        let text = try String(contentsOf: writer.url, encoding: .utf8)
        #expect(text.isEmpty)
    }

    @Test("The transcript path always resolves to a complete file across a rewrite")
    func atomicVisibility() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = TranscriptStore(directory: dir)
        let session = CaptureSession(
            platform: .zoom, meetingId: "a", title: "Atomic",
            startedAt: Date(timeIntervalSinceReferenceDate: 0)
        )
        let writer = try store.makeWriter(for: session)
        let first = "A: one\nB: two"
        let second = "A: one\nB: two revised and longer\nC: three"
        try writer.rewrite(first)
        // A reader by path between rewrites sees a complete transcript.
        #expect(try String(contentsOf: writer.url, encoding: .utf8) == first + "\n")
        try writer.rewrite(second)
        // After the next atomic replace it sees the complete new one, never a mix.
        let after = try String(contentsOf: writer.url, encoding: .utf8)
        #expect(after == second + "\n")
        #expect(!after.contains("twoC"))  // no torn concatenation of old+new
    }
}

// MARK: - Capture engine

@MainActor
@Suite("Capture engine")
struct CaptureEngineTests {
    private func engine(
        source: MeetingSource,
        dir: URL,
        trusted: Bool = true,
        graceWindow: TimeInterval = 90
    ) -> CaptureEngine {
        CaptureEngine(
            source: source,
            store: TranscriptStore(directory: dir),
            authorizer: trusted ? AlwaysTrustedAuthorizer() : AlwaysUntrustedAuthorizer(),
            graceWindow: graceWindow,
            calendar: .current
        )
    }

    @Test("Starts in needsPermission when Accessibility is not granted")
    func gatedByPermission() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let eng = engine(source: NullMeetingSource(), dir: dir, trusted: false)
        #expect(eng.phase == .needsPermission)
    }

    @Test("Starts idle when Accessibility is granted")
    func idleWhenTrusted() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let eng = engine(source: NullMeetingSource(), dir: dir, trusted: true)
        #expect(eng.phase == .idle)
    }

    @Test("A tick without permission never starts a session")
    func tickGated() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = FakeMeetingSource([makeObs(text: "A\nB")])
        let eng = engine(source: source, dir: dir, trusted: false)
        eng.tick(now: Date(timeIntervalSinceReferenceDate: 0))
        #expect(eng.phase == .needsPermission)
        #expect(eng.activeSession == nil)
    }

    @Test("recordingURL is the session's file while capturing and nil after it ends")
    func recordingURLFollowsTheSession() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = FakeMeetingSource([makeObs(text: "A\nB")])
        let eng = engine(source: source, dir: dir, graceWindow: 1)
        #expect(eng.recordingURL == nil)
        eng.tick(now: Date(timeIntervalSinceReferenceDate: 0))
        let url = try #require(eng.recordingURL)
        #expect(FileManager.default.fileExists(atPath: url.path))
        eng.finishCurrentSession()
        #expect(eng.recordingURL == nil)
        #expect(eng.lastSavedURL == url)
    }

    @Test("Ticks drive a full session and write an ordered transcript")
    func scriptedCapture() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = FakeMeetingSource([
            makeObs(id: "m-9", title: "Design review", text: "A\nB"),
            makeObs(id: "m-9", title: "Design review", text: "B\nC"),
            makeObs(id: "m-9", title: "Design review", text: "C\nD"),
            nil
        ])
        let eng = engine(source: source, dir: dir, graceWindow: 90)
        let base = Date(timeIntervalSinceReferenceDate: 2_000_000)

        eng.tick(now: base)
        #expect(eng.phase == .capturing)
        #expect(eng.activeSession?.meetingId == "m-9")
        #expect(eng.activeSession?.title == "Design review")

        eng.tick(now: base.addingTimeInterval(2))
        eng.tick(now: base.addingTimeInterval(4))
        #expect(eng.phase == .capturing)
        #expect(eng.capturedLineCount == 4)

        // Well past the grace window with no meeting: the session ends.
        eng.tick(now: base.addingTimeInterval(200))
        #expect(eng.phase == .idle)
        #expect(eng.activeSession == nil)

        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
            .filter { $0.hasSuffix(".txt") }
        #expect(files.count == 1)
        let content = try String(contentsOf: dir.appendingPathComponent(files[0]), encoding: .utf8)
        // A and B are stamped at the first tick, C and D at their arrival ticks.
        let t0 = TranscriptTimestamp.bracket(base)
        let t2 = TranscriptTimestamp.bracket(base.addingTimeInterval(2))
        let t4 = TranscriptTimestamp.bracket(base.addingTimeInterval(4))
        #expect(content == "\(t0) A\n\(t0) B\n\(t2) C\n\(t4) D\n")

        // The captured title is persisted in a sidecar beside the transcript.
        let transcript = dir.appendingPathComponent(files[0])
        let sidecar = try #require(TranscriptSidecar.load(forTranscript: transcript))
        #expect(sidecar.title == "Design review")
        // The duration is persisted too: the span from the first stamp (base, for
        // A and B) to the last (base+4, for D) is 4 seconds.
        #expect(sidecar.duration == 4)
    }

    @Test("A session that captures no lines leaves no empty transcript file")
    func emptySessionLeavesNoFile() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        // A meeting is detected (active session) but no caption text ever arrives,
        // as with a Slack huddle that exposes no transcript. The session must not
        // leave a 0-byte .txt behind to pollute the Notes list and trigger a
        // "too short to summarize" skip on backfill.
        let source = FakeMeetingSource([
            makeObs(id: "m-empty", title: "Silent huddle", text: ""),
            nil
        ])
        let eng = engine(source: source, dir: dir, graceWindow: 90)
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)

        eng.tick(now: base)
        #expect(eng.phase == .capturing)
        #expect(eng.capturedLineCount == 0)

        // Next tick returns no observation; past the grace window the session ends.
        eng.tick(now: base.addingTimeInterval(200))
        #expect(eng.phase == .idle)
        #expect(eng.lastSaved == nil)

        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
            .filter { $0.hasSuffix(".txt") }
        #expect(files.isEmpty)
    }

    @Test("Back-to-back meetings with empty ids split into two transcripts via the connected-time reset")
    func backToBackSplitsByConnectedReset() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        // Two untitled Zoom meetings with empty ids, back-to-back within the
        // grace window. The elapsed-since-join timer resets on the new join,
        // which is the only cross-meeting signal when the id is empty. Without
        // the reset detection these merge into one file (the reported bug).
        let source = FakeMeetingSource([
            makeObs(id: "", title: "Untitled meeting", text: "A\nB", connected: 3595),
            makeObs(id: "", title: "Untitled meeting", text: "B\nC", connected: 3598),
            makeObs(id: "", title: "Untitled meeting", text: "X\nY", connected: 3),   // reset: new meeting
            makeObs(id: "", title: "Untitled meeting", text: "Y\nZ", connected: 6),
            nil
        ])
        let eng = engine(source: source, dir: dir, graceWindow: 90)
        let base = Date(timeIntervalSinceReferenceDate: 6_000_000)

        eng.tick(now: base)
        eng.tick(now: base.addingTimeInterval(3))
        // The third tick sees the timer reset: session one finalizes, two begins.
        eng.tick(now: base.addingTimeInterval(9))
        #expect(eng.phase == .capturing)
        eng.tick(now: base.addingTimeInterval(12))
        // No meeting, then past grace: session two finalizes.
        eng.tick(now: base.addingTimeInterval(200))
        #expect(eng.phase == .idle)

        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
            .filter { $0.hasSuffix(".txt") }
            .sorted()
        #expect(files.count == 2)
        // The two transcripts hold their own meetings, not one merged blob.
        let contents = try files.map {
            try String(contentsOf: dir.appendingPathComponent($0), encoding: .utf8)
        }
        let merged = contents.joined()
        #expect(merged.contains("A") && merged.contains("B"))
        #expect(merged.contains("X") && merged.contains("Y") && merged.contains("Z"))
        // Neither file contains both meetings' distinct lines.
        for content in contents {
            let hasFirst = content.contains("A")
            let hasSecond = content.contains("Z")
            #expect(!(hasFirst && hasSecond), "a transcript merged both meetings")
        }
    }

    @Test("A brief gap within grace keeps one session and appends after rejoin")
    func gapWithinGrace() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = FakeMeetingSource([
            makeObs(id: "m-1", text: "A\nB"),
            nil,                              // brief drop, within grace
            makeObs(id: "m-1", text: "B\nC")  // rejoin
        ])
        let eng = engine(source: source, dir: dir, graceWindow: 90)
        let base = Date(timeIntervalSinceReferenceDate: 3_000_000)

        eng.tick(now: base)
        eng.tick(now: base.addingTimeInterval(10))   // gap, still within grace
        #expect(eng.activeSession?.meetingId == "m-1")
        eng.tick(now: base.addingTimeInterval(20))   // rejoin
        #expect(eng.phase == .capturing)
        #expect(eng.capturedLineCount == 3)          // A, B, C
    }

    @Test("Finish current session finalizes but keeps watching")
    func finishKeepsWatching() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let spy = SpyNotifier()
        let source = FakeMeetingSource([
            makeObs(id: "m-1", title: "Standup", text: "A\nB"),
            makeObs(id: "m-2", title: "Design", text: "C\nD")
        ])
        let eng = CaptureEngine(
            source: source,
            store: TranscriptStore(directory: dir),
            authorizer: AlwaysTrustedAuthorizer(),
            notifier: spy,
            graceWindow: 90,
            calendar: .current
        )
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)

        eng.tick(now: base)
        #expect(eng.phase == .capturing)

        // Manual finish: transcript is saved and the session is cleared, so a
        // later summarize-on-end sees it exactly like a natural end.
        eng.finishCurrentSession()
        #expect(eng.phase == .idle)
        #expect(eng.activeSession == nil)
        #expect(spy.saved.count == 1)
        #expect(spy.saved.first?.title == "Standup")

        // The watcher was not stopped: the next observed meeting starts fresh.
        eng.tick(now: base.addingTimeInterval(5))
        #expect(eng.phase == .capturing)
        #expect(eng.activeSession?.meetingId == "m-2")
        #expect(eng.activeSession?.title == "Design")
    }

    // 2026-12-04 audit: Stop during a live meeting reset the coordinator, and
    // the next poll opened a new transcript for the same meeting. The menu bar
    // panel and the capture detail view both call finishCurrentSession(), so
    // these tests cover both Stop controls.
    private func spiedEngine(_ queue: [MeetingObservation?], dir: URL) -> (CaptureEngine, SpyNotifier) {
        let spy = SpyNotifier()
        let eng = CaptureEngine(
            source: FakeMeetingSource(queue),
            store: TranscriptStore(directory: dir),
            authorizer: AlwaysTrustedAuthorizer(),
            notifier: spy,
            graceWindow: 90,
            calendar: .current
        )
        return (eng, spy)
    }

    private func transcriptCount(_ dir: URL) throws -> Int {
        try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".txt") }.count
    }

    @Test("Stop during a live meeting starts no new transcript on later polls")
    func stopIgnoresLiveMeeting() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let (eng, spy) = spiedEngine([
            makeObs(id: "m-1", title: "Standup", text: "A\nB"),
            makeObs(id: "m-1", title: "Standup", text: "B\nC"),
            makeObs(id: "m-1", title: "Standup", text: "C\nD"),
            makeObs(id: "m-1", title: "Standup", text: "D\nE")
        ], dir: dir)
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)

        eng.tick(now: base)
        eng.finishCurrentSession()
        for i in 1...3 {
            eng.tick(now: base.addingTimeInterval(Double(i) * 2))
            #expect(eng.phase == .idle)
            #expect(eng.activeSession == nil)
            #expect(eng.recordingURL == nil)
        }
        #expect(spy.started == ["Standup"])
        #expect(spy.saved.count == 1)
        #expect(try transcriptCount(dir) == 1)
    }

    @Test("The stopped meeting ending clears the ignore")
    func stoppedMeetingEndClearsIgnore() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let (eng, spy) = spiedEngine([
            makeObs(id: "m-1", title: "Standup", text: "A"),
            makeObs(id: "m-1", title: "Standup", text: "B"),   // ignored
            nil,                                               // gone past grace: ended
            makeObs(id: "m-1", title: "Standup", text: "C")    // records again
        ], dir: dir)
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)

        eng.tick(now: base)
        eng.finishCurrentSession()
        eng.tick(now: base.addingTimeInterval(2))
        #expect(eng.phase == .idle)
        eng.tick(now: base.addingTimeInterval(200))
        eng.tick(now: base.addingTimeInterval(300))
        #expect(eng.phase == .capturing)
        #expect(spy.started == ["Standup", "Standup"])
    }

    @Test("A different meeting after Stop records at once")
    func differentMeetingAfterStopRecords() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let (eng, spy) = spiedEngine([
            makeObs(id: "m-1", title: "Standup", text: "A"),
            makeObs(id: "m-1", title: "Standup", text: "B"),   // ignored
            makeObs(id: "m-2", title: "Design", text: "C")
        ], dir: dir)
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)

        eng.tick(now: base)
        eng.finishCurrentSession()
        eng.tick(now: base.addingTimeInterval(2))
        eng.tick(now: base.addingTimeInterval(4))
        #expect(eng.phase == .capturing)
        #expect(eng.activeSession?.meetingId == "m-2")
        #expect(eng.capturedLineCount == 1)
        #expect(spy.started == ["Standup", "Design"])
        #expect(spy.saved.count == 1)   // Design is still open
    }

    @Test("Turning watching off does not ignore the meeting")
    func stopPollingDoesNotIgnore() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let (eng, spy) = spiedEngine([
            makeObs(id: "m-1", title: "Standup", text: "A"),
            makeObs(id: "m-1", title: "Standup", text: "B")
        ], dir: dir)
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)

        eng.tick(now: base)
        eng.stopPolling()
        eng.tick(now: base.addingTimeInterval(2))
        #expect(eng.phase == .capturing)
        #expect(spy.started == ["Standup", "Standup"])
    }

    @Test("Notifies on recording start and once on transcript save")
    func notifiesLifecycle() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let spy = SpyNotifier()
        let source = FakeMeetingSource([
            makeObs(id: "m-1", title: "Weekly sync", text: "A\nB"),
            makeObs(id: "m-1", title: "Weekly sync", text: "B\nC"),
            nil
        ])
        let eng = CaptureEngine(
            source: source,
            store: TranscriptStore(directory: dir),
            authorizer: AlwaysTrustedAuthorizer(),
            notifier: spy,
            graceWindow: 90,
            calendar: .current
        )
        let base = Date(timeIntervalSinceReferenceDate: 4_000_000)

        eng.tick(now: base)
        eng.tick(now: base.addingTimeInterval(2))
        eng.tick(now: base.addingTimeInterval(200))   // past grace: session ends, transcript saved

        #expect(spy.started == ["Weekly sync"])
        #expect(spy.saved.count == 1)
        #expect(spy.saved.first?.title == "Weekly sync")
        #expect(spy.saved.first?.count == 3)          // A, B, C
    }

    @Test("A live source process holds the session past the grace window")
    func processRunningHoldsSession() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        // One observation, then the meeting UI goes unreachable while Zoom stays
        // alive (screen share): the fake reports the process still running.
        let source = FakeMeetingSource(
            [makeObs(id: "m-1", title: "Weekly sync", text: "A\nB")],
            processRunning: true
        )
        let eng = engine(source: source, dir: dir, graceWindow: 30)
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)

        eng.tick(now: base)
        #expect(eng.phase == .capturing)
        // Past the 30s grace window with no observation, but the app is still
        // running: the session is held on the longer process-running grace so a
        // screen share does not fragment the transcript.
        eng.tick(now: base.addingTimeInterval(50))
        #expect(eng.phase == .capturing)
        #expect(eng.activeSession?.meetingId == "m-1")
        // Once the process-running grace also elapses, a truly ended meeting
        // finalizes instead of lingering for ten minutes.
        eng.tick(now: base.addingTimeInterval(100))
        #expect(eng.phase == .idle)
        #expect(eng.activeSession == nil)
    }

    @Test("Another platform's running app does not hold a finished session")
    func otherPlatformProcessDoesNotHold() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        // A Slack huddle ends while the Zoom app sits open with no meeting. The
        // fake reports a running process for Zoom only, which is what the real
        // composite source now does. The Slack session must end on the ordinary
        // grace, not be held for the process grace by an unrelated app.
        let slack = MeetingObservation(
            platform: .slack, meetingId: "", rawTitle: "Huddle", transcriptText: "A\nB"
        )
        let source = FakeMeetingSource([slack], processRunning: true, runningPlatform: .zoom)
        let eng = engine(source: source, dir: dir, graceWindow: 30)
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)

        eng.tick(now: base)
        #expect(eng.activeSession?.platform == .slack)
        // Past the 30s grace, well inside the 90s process grace: with the OR'd
        // probe this stayed open; it must end.
        eng.tick(now: base.addingTimeInterval(50))
        #expect(eng.phase == .idle)
        #expect(eng.activeSession == nil)
    }

    @Test("Stopping the watcher finalizes the active session")
    func stopPollingFinalizes() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = FakeMeetingSource([makeObs(id: "m-1", title: "Weekly sync", text: "A\nB")])
        let eng = engine(source: source, dir: dir)
        eng.tick(now: Date(timeIntervalSinceReferenceDate: 5_000_000))
        #expect(eng.phase == .capturing)

        // stopPolling with no timer running is the same teardown the toggle
        // drives; it must not leave the session, the writer, or the phase behind.
        eng.stopPolling()

        #expect(eng.activeSession == nil)
        #expect(eng.phase == .idle)
        #expect(eng.isPolling == false)
        let saved = try #require(eng.lastSaved)
        #expect(saved.context.title == "Weekly sync")
        #expect(FileManager.default.fileExists(atPath: TranscriptSidecar.url(forTranscript: saved.url).path))
    }

    @Test("A WebEx call that swaps windows finalizes once, under the meeting subject")
    func webexWindowSwapFinalizesOnce() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        // Capture begins in the floating window (chrome title, no subject), the
        // main window then shows the subject, and the call keeps swapping. All
        // one call: one transcript, one sidecar, titled for the meeting.
        func webex(_ title: String, _ text: String, _ elapsed: Int) -> MeetingObservation {
            MeetingObservation(platform: .webex, meetingId: "", rawTitle: title,
                               transcriptText: text, connectedElapsed: elapsed)
        }
        let chrome = "Webex multitasking floating window"
        let subject = "AWS: FS - Bedrock sync"
        let source = FakeMeetingSource([
            webex(chrome, "Ruchi Agrawal: first line", 30),
            webex(subject, "Ruchi Agrawal: first line\nBen Schiborr: second line", 32),
            webex(chrome, "Ben Schiborr: second line\nRuchi Agrawal: third line", 34),
            webex(subject, "Ruchi Agrawal: third line", 36),
        ])
        let eng = engine(source: source, dir: dir, graceWindow: 30)
        var saved: [SavedTranscript] = []
        eng.onTranscriptSaved = { saved.append($0) }
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)
        for i in 0..<4 { eng.tick(now: base.addingTimeInterval(Double(i) * 2)) }
        eng.tick(now: base.addingTimeInterval(100))   // past grace: finalize

        #expect(saved.count == 1)
        let only = try #require(saved.first)
        #expect(only.context.title == subject)
        let sidecar = try #require(TranscriptSidecar.load(forTranscript: only.url))
        #expect(sidecar.title == subject)
        let text = try String(contentsOf: only.url, encoding: .utf8)
        #expect(text.contains("first line"))
        #expect(text.contains("third line"))
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".txt") }
        #expect(files.count == 1)
    }

    @Test("Finalize hands the saved transcript to the registered callback")
    func finalizeInvokesCallback() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = FakeMeetingSource([makeObs(id: "m-1", title: "Weekly sync", text: "A\nB")])
        let eng = engine(source: source, dir: dir, graceWindow: 30)
        var received: [SavedTranscript] = []
        eng.onTranscriptSaved = { received.append($0) }
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)

        eng.tick(now: base)
        eng.tick(now: base.addingTimeInterval(100))   // past grace: finalize

        #expect(received.count == 1)
        #expect(received.first == eng.lastSaved)
        #expect(received.first?.context.title == "Weekly sync")
    }

    @Test("A Zoom screen share finalizes one transcript under the topic, with one notification each")
    func zoomShareTabFinalizesOnce() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        // The 2026-10-27 call: the title flipped between the topic and Zoom's
        // share-view tab while captions kept arriving. Each flip used to
        // finalize a transcript, post two notifications, and queue a summary.
        let topic = "FS SBR"
        let tab = "Kyla Wisniewski's screen, selected"
        func zoom(_ title: String, _ text: String) -> MeetingObservation {
            MeetingObservation(platform: .zoom, meetingId: "", rawTitle: title,
                               transcriptText: text, connectedElapsed: 0)
        }
        let spy = SpyNotifier()
        let source = FakeMeetingSource([
            zoom(topic, "Ajay: first line"),
            zoom(tab, "Ajay: first line\nKyla: second line"),
            zoom(topic, "Kyla: second line\nAjay: third line"),
            zoom(tab, "Ajay: third line\nKyla: fourth line"),
        ])
        let eng = CaptureEngine(
            source: source,
            store: TranscriptStore(directory: dir),
            authorizer: AlwaysTrustedAuthorizer(),
            notifier: spy,
            graceWindow: 30,
            calendar: .current
        )
        var saved: [SavedTranscript] = []
        eng.onTranscriptSaved = { saved.append($0) }
        let base = Date(timeIntervalSinceReferenceDate: 5_000_000)
        for i in 0..<4 { eng.tick(now: base.addingTimeInterval(Double(i) * 2)) }
        eng.tick(now: base.addingTimeInterval(100))   // past grace: finalize

        #expect(spy.started == [topic])
        #expect(spy.saved.count == 1)
        #expect(saved.count == 1)
        let only = try #require(saved.first)
        #expect(only.context.title == topic)
        let sidecar = try #require(TranscriptSidecar.load(forTranscript: only.url))
        #expect(sidecar.title == topic)
        let text = try String(contentsOf: only.url, encoding: .utf8)
        #expect(text.contains("first line"))
        #expect(text.contains("fourth line"))
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".txt") }
        #expect(files.count == 1)
    }
}
