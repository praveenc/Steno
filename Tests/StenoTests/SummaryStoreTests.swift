import Foundation
import Testing
@testable import StenoCore

@Suite("Summary store")
struct SummaryStoreTests {
    private let utc = TimeZone(identifier: "UTC")!

    private func tempDir() -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("StenoStore-\(UUID().uuidString)", isDirectory: true)
    }

    private func transcript(_ name: String) -> URL {
        URL(fileURLWithPath: "/transcripts").appendingPathComponent(name)
    }

    private func day(hour: Int, minute: Int) -> Date {
        var c = DateComponents()
        c.year = 2026; c.month = 7; c.day = 18; c.hour = hour; c.minute = minute
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = utc
        return cal.date(from: c)!
    }

    private func mdFiles(in dir: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "md" }
    }

    @Test("write creates a dated, titled Markdown note")
    func writeCreatesFriendlyName() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = SummaryStore(directory: dir)
        let t = transcript("Zoom_m1_2026-07-18_09-30-00.txt")
        let url = try store.write(
            summary: MeetingSummary(title: "Weekly sync", overview: "o"),
            forTranscript: t,
            date: day(hour: 9, minute: 30),
            platform: "Zoom",
            timeZone: utc
        )
        #expect(url.lastPathComponent == "2026-07-18 Weekly sync.md")
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    @Test("index, noteURL, and hasSummary resolve a note by its source")
    func indexBySource() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = SummaryStore(directory: dir)
        let t = transcript("Zoom_m1_2026-07-18_09-30-00.txt")
        _ = try store.write(
            summary: MeetingSummary(title: "Weekly sync", overview: "o"),
            forTranscript: t,
            date: day(hour: 9, minute: 30),
            platform: "Zoom",
            timeZone: utc
        )

        #expect(store.hasSummary(forTranscript: t))
        #expect(store.index()[t.lastPathComponent]?.title == "Weekly sync")
        #expect(store.noteURL(forTranscript: t)?.lastPathComponent == "2026-07-18 Weekly sync.md")

        let other = transcript("Zoom_m2_2026-07-18_10-00-00.txt")
        #expect(!store.hasSummary(forTranscript: other))
        #expect(store.noteURL(forTranscript: other) == nil)
    }

    @Test("two same-day meetings sharing a title disambiguate with a time suffix")
    func sameDayCollisionSuffix() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = SummaryStore(directory: dir)
        let t1 = transcript("Zoom_m1_2026-07-18_09-30-00.txt")
        let t2 = transcript("Zoom_m2_2026-07-18_11-45-00.txt")
        let u1 = try store.write(
            summary: MeetingSummary(title: "Standup", overview: "o"),
            forTranscript: t1, date: day(hour: 9, minute: 30), platform: "Zoom", timeZone: utc
        )
        let u2 = try store.write(
            summary: MeetingSummary(title: "Standup", overview: "o"),
            forTranscript: t2, date: day(hour: 11, minute: 45), platform: "Zoom", timeZone: utc
        )
        #expect(u1.lastPathComponent == "2026-07-18 Standup.md")
        #expect(u2.lastPathComponent == "2026-07-18 Standup 1145.md")
        #expect(store.hasSummary(forTranscript: t1))
        #expect(store.hasSummary(forTranscript: t2))
        #expect(try mdFiles(in: dir).count == 2)
    }

    @Test("re-summarizing with a changed title keeps exactly one note")
    func reSummarizeKeepsOneNote() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = SummaryStore(directory: dir)
        let t = transcript("Zoom_m1_2026-07-18_09-30-00.txt")
        let first = try store.write(
            summary: MeetingSummary(title: "Draft title", overview: "o"),
            forTranscript: t, date: day(hour: 9, minute: 30), platform: "Zoom", timeZone: utc
        )
        let second = try store.write(
            summary: MeetingSummary(title: "Final title", overview: "o"),
            forTranscript: t, date: day(hour: 9, minute: 30), platform: "Zoom", timeZone: utc
        )
        #expect(first.lastPathComponent == "2026-07-18 Draft title.md")
        #expect(second.lastPathComponent == "2026-07-18 Final title.md")
        #expect(!FileManager.default.fileExists(atPath: first.path))
        #expect(try mdFiles(in: dir).count == 1)
        #expect(store.noteURL(forTranscript: t)?.lastPathComponent == second.lastPathComponent)
    }

    @Test("re-summarizing with an unchanged title overwrites in place")
    func reSummarizeSameTitleOverwrites() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = SummaryStore(directory: dir)
        let t = transcript("Zoom_m1_2026-07-18_09-30-00.txt")
        let a = try store.write(
            summary: MeetingSummary(title: "Sync", overview: "first pass"),
            forTranscript: t, date: day(hour: 9, minute: 30), platform: "Zoom", timeZone: utc
        )
        let b = try store.write(
            summary: MeetingSummary(title: "Sync", overview: "second pass"),
            forTranscript: t, date: day(hour: 9, minute: 30), platform: "Zoom", timeZone: utc
        )
        #expect(a == b)
        #expect(try mdFiles(in: dir).count == 1)
        #expect(try String(contentsOf: b, encoding: .utf8).contains("second pass"))
    }
}
