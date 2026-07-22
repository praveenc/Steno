import Foundation
import Testing
@testable import StenoCore

@Suite("Transcript timestamps and duration")
struct TranscriptTimestampTests {

    private func tempDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("steno-ts-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    // MARK: - Formatting

    @Test("bracket round-trips through parseLeading")
    func bracketRoundTrip() {
        let date = Date(timeIntervalSince1970: 1_770_000_000)
        let line = "\(TranscriptTimestamp.bracket(date)) Alice: hello"
        let parsed = try? #require(TranscriptTimestamp.parseLeading(line))
        // Second precision: the round-trip is exact to the whole second.
        #expect(abs((parsed ?? .distantPast).timeIntervalSince(date)) < 1)
    }

    @Test("parseLeading is nil for a line with no stamp")
    func parseLeadingNone() {
        #expect(TranscriptTimestamp.parseLeading("Alice: hello") == nil)
        #expect(TranscriptTimestamp.parseLeading("") == nil)
        #expect(TranscriptTimestamp.parseLeading("[not a date] hi") == nil)
    }

    @Test("span returns the first and last stamps across a transcript")
    func spanFirstLast() {
        let a = Date(timeIntervalSince1970: 1_770_000_000)
        let b = a.addingTimeInterval(1800)
        let mid = a.addingTimeInterval(600)
        let transcript = [
            "\(TranscriptTimestamp.bracket(a)) A: one",
            "\(TranscriptTimestamp.bracket(mid)) B: two",
            "\(TranscriptTimestamp.bracket(b)) A: three",
        ].joined(separator: "\n")
        let span = try? #require(TranscriptTimestamp.span(in: transcript))
        #expect(abs((span?.first ?? .distantPast).timeIntervalSince(a)) < 1)
        #expect(abs((span?.last ?? .distantPast).timeIntervalSince(b)) < 1)
    }

    @Test("span is nil when no line carries a stamp")
    func spanNone() {
        #expect(TranscriptTimestamp.span(in: "A: one\nB: two") == nil)
    }

    @Test("strip removes the leading stamp and one space, leaving bare lines")
    func stripStamps() {
        let a = Date(timeIntervalSince1970: 1_770_000_000)
        let stamped = "\(TranscriptTimestamp.bracket(a)) Alice: hi\n\(TranscriptTimestamp.bracket(a)) Bob: hey"
        #expect(TranscriptTimestamp.strip(stamped) == "Alice: hi\nBob: hey")
    }

    @Test("strip leaves stamp-less lines unchanged")
    func stripLegacy() {
        #expect(TranscriptTimestamp.strip("Alice: hi\nBob: hey") == "Alice: hi\nBob: hey")
    }

    // MARK: - Accumulator stamping

    @Test("a newly appended line is stamped with the poll time")
    func appendStamps() {
        var acc = TranscriptAccumulator()
        let now = Date(timeIntervalSince1970: 1_770_000_000)
        acc.ingest(visible: [CapturedLine(speaker: "Alice", text: "hi")], now: now)
        #expect(acc.lines.first?.timestamp == now)
    }

    @Test("progressive growth keeps the first stamp, not the later poll time")
    func progressiveKeepsFirstStamp() {
        var acc = TranscriptAccumulator()
        let t1 = Date(timeIntervalSince1970: 1_770_000_000)
        let t2 = t1.addingTimeInterval(3)
        acc.ingest(visible: [CapturedLine(speaker: "Alice", text: "Can you")], now: t1)
        acc.ingest(visible: [CapturedLine(speaker: "Alice", text: "Can you hear me")], now: t2)
        #expect(acc.lines.count == 1)
        #expect(acc.lines.first?.text == "Can you hear me")
        #expect(acc.lines.first?.timestamp == t1)
    }

    @Test("dedup ignores the timestamp: a repeat within the window is not re-added")
    func dedupIgnoresTimestamp() {
        var acc = TranscriptAccumulator()
        let t1 = Date(timeIntervalSince1970: 1_770_000_000)
        acc.ingest(visible: [CapturedLine(speaker: "Alice", text: "Yes")], now: t1)
        acc.ingest(visible: [CapturedLine(speaker: "Alice", text: "Yes")], now: t1.addingTimeInterval(5))
        #expect(acc.lines.count == 1)
    }

    // MARK: - Duration from the transcript

    @Test("fromTranscript derives duration from the caption span, not mtime")
    func durationFromSpan() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("Zoom_x_2026-07-18_09-00-00.txt")
        let a = Date(timeIntervalSince1970: 1_770_000_000)
        let b = a.addingTimeInterval(1500) // 25 minutes
        let transcript = "\(TranscriptTimestamp.bracket(a)) A: one\n\(TranscriptTimestamp.bracket(b)) B: two\n"
        try transcript.write(to: url, atomically: true, encoding: .utf8)
        let duration = try #require(MeetingContext.fromTranscript(url).duration)
        // Span is 1500s; mtime (just now) would give a wildly different value.
        #expect(abs(duration - 1500) < 1)
    }

    @Test("fromTranscript falls back to the mtime span for a stamp-less transcript")
    func durationFallsBackToMtime() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("Zoom_x_2026-07-18_09-00-00.txt")
        try "A: one\nB: two\n".write(to: url, atomically: true, encoding: .utf8)
        // File-name start is 2026-07-18 09:00:00 local; set mtime 20 minutes on.
        let start = TranscriptFileName.parse(url.lastPathComponent)?.start
        let mtime = try #require(start).addingTimeInterval(1200)
        try FileManager.default.setAttributes([.modificationDate: mtime], ofItemAtPath: url.path)
        let duration = try #require(MeetingContext.fromTranscript(url).duration)
        #expect(abs(duration - 1200) < 2)
    }
}
