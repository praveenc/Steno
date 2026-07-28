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
}

private func makeObs(
    id: String = "m-1",
    title: String = "Weekly sync",
    text: String = ""
) -> MeetingObservation {
    MeetingObservation(platform: .zoom, meetingId: id, rawTitle: title, transcriptText: text)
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
    @Test("Appends lines in order and reads back with trailing newlines")
    func roundTrip() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = TranscriptStore(directory: dir)
        let session = CaptureSession(
            platform: .zoom,
            meetingId: "abc",
            title: "Design review",
            startedAt: Date(timeIntervalSinceReferenceDate: 0)
        )
        let writer = try store.makeWriter(for: session)
        try writer.append(["A", "B"])
        try writer.append(["C"])
        writer.close()

        let text = try String(contentsOf: writer.url, encoding: .utf8)
        #expect(text == "A\nB\nC\n")
    }

    @Test("Appending nothing is a no-op")
    func emptyAppend() throws {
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
        try writer.append([])
        writer.close()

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
        writer.close()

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
        writer.close()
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
        writer.close()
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
        writer.close()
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
        writer.close()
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

    @Test("Stop finalizes and returns to idle")
    func stopCapture() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = FakeMeetingSource([makeObs(id: "m-1", text: "A")])
        let eng = engine(source: source, dir: dir)
        eng.tick(now: Date(timeIntervalSinceReferenceDate: 0))
        #expect(eng.phase == .capturing)
        eng.stopCapture()
        #expect(eng.phase == .idle)
        #expect(eng.activeSession == nil)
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
}
