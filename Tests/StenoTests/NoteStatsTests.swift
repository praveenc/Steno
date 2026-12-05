import Foundation
import Testing
@testable import StenoCore

@Suite("Note stats")
struct NoteStatsTests {
    private func entry(_ name: String, summary: Bool, duration: TimeInterval?) -> NoteEntry {
        NoteEntry(
            transcriptURL: URL(fileURLWithPath: "/tmp/\(name).txt"),
            title: name,
            platform: "Zoom",
            date: Date(timeIntervalSinceReferenceDate: 0),
            hasSummary: summary,
            duration: duration
        )
    }

    @Test("Totals and averages count only known durations; unsummarized is counted")
    func stats() {
        let stats = NotesBrowserModel.stats(for: [
            entry("a", summary: true, duration: 1800),
            entry("b", summary: false, duration: 3600),
            entry("c", summary: false, duration: nil)
        ])
        #expect(stats == NoteStats(count: 3, totalDuration: 5400, averageDuration: 2700, unsummarized: 2))
    }

    @Test("The meeting being recorded is not counted as having no summary")
    func recordingNotUnsummarized() {
        var live = entry("live", summary: false, duration: nil)
        live.isRecording = true
        let stats = NotesBrowserModel.stats(for: [live, entry("b", summary: false, duration: 600)])
        #expect(stats.count == 2)
        #expect(stats.unsummarized == 1)
    }

    @Test("No meetings, or no known durations, yields no average")
    func empty() {
        #expect(NotesBrowserModel.stats(for: []) == NoteStats(count: 0, totalDuration: 0, averageDuration: nil, unsummarized: 0))
        #expect(NotesBrowserModel.stats(for: [entry("a", summary: true, duration: nil)]).averageDuration == nil)
    }
}

@MainActor
@Suite("No summary filter")
struct NoSummaryFilterTests {
    private func entry(_ name: String, summary: Bool) -> NoteEntry {
        NoteEntry(
            transcriptURL: URL(fileURLWithPath: "/tmp/\(name).txt"),
            title: name,
            platform: "Zoom",
            date: Date(timeIntervalSinceReferenceDate: 0),
            hasSummary: summary
        )
    }

    @Test("Keeps only unsummarized meetings and drops weeks left empty")
    func filters() {
        let sections = [
            NoteSection(id: Date(timeIntervalSinceReferenceDate: 7), title: "This Week", subtitle: "", entries: [
                entry("a", summary: true), entry("b", summary: false)
            ]),
            NoteSection(id: Date(timeIntervalSinceReferenceDate: 0), title: "Last Week", subtitle: "", entries: [
                entry("c", summary: true)
            ])
        ]
        let filtered = NotesBrowserModel.ListScope.noSummary.apply(to: sections)
        #expect(filtered.map(\.title) == ["This Week"])
        #expect(filtered.first?.entries.map(\.title) == ["b"])
    }

    @Test("The no-summary filter leaves out the meeting being recorded")
    func filterSkipsRecording() {
        var live = entry("live", summary: false)
        live.isRecording = true
        let sections = [
            NoteSection(id: Date(timeIntervalSinceReferenceDate: 7), title: "This Week", subtitle: "", entries: [
                live, entry("b", summary: false)
            ]),
            NoteSection(id: Date(timeIntervalSinceReferenceDate: 0), title: "Last Week", subtitle: "", entries: [live])
        ]
        let filtered = NotesBrowserModel.ListScope.noSummary.apply(to: sections)
        #expect(filtered.map(\.title) == ["This Week"])
        #expect(filtered.first?.entries.map(\.title) == ["b"])
    }
}
