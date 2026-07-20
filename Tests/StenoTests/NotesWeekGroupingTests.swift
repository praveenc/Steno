import Foundation
import Testing
@testable import StenoCore

/// Grouping and search for the Notes browser. Exercises the pure, nonisolated
/// `group` and `weekRangeString` helpers against a fixed Gregorian, Sunday-start,
/// UTC calendar so week boundaries and labels are deterministic.
@Suite("Notes week grouping")
struct NotesWeekGroupingTests {

    /// A fixed calendar: Gregorian, UTC, en_US_POSIX, Sunday-start, weeks may
    /// have a single day in the first week. Makes bucketing reproducible.
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.locale = Locale(identifier: "en_US_POSIX")
        c.firstWeekday = 1
        c.minimumDaysInFirstWeek = 1
        return c
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        cal.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func makeEntry(_ title: String, _ platform: String, _ date: Date) -> NoteEntry {
        NoteEntry(
            transcriptURL: URL(fileURLWithPath: "/tmp/\(title).txt"),
            title: title,
            platform: platform,
            date: date,
            hasSummary: false
        )
    }

    /// Four meetings across three weeks, most recent first (as `refresh` sorts).
    private func fixture() -> [NoteEntry] {
        [
            makeEntry("Design Review", "Slack", day(2026, 7, 18)),
            makeEntry("Standup", "Zoom", day(2026, 7, 15)),
            makeEntry("One on One", "Zoom", day(2026, 7, 8)),
            makeEntry("Planning", "WebEx", day(2026, 6, 20)),
        ]
    }

    @Test("groups into weekly sections with relative labels, newest first")
    func groupsByWeek() throws {
        let now = day(2026, 7, 15)
        let sections = NotesBrowserModel.group(fixture(), now: now, calendar: cal)

        #expect(sections.count == 3)

        let thisWeek = try #require(sections.first)
        #expect(thisWeek.title == "This Week")
        #expect(thisWeek.entries.map(\.title) == ["Design Review", "Standup"])
        #expect(thisWeek.subtitle.hasPrefix("Jul 12 to 18, 2026 \u{2022} W"))

        let lastWeek = sections[1]
        #expect(lastWeek.title == "Last Week")
        #expect(lastWeek.entries.map(\.title) == ["One on One"])
        #expect(lastWeek.subtitle.hasPrefix("Jul 5 to 11, 2026 \u{2022} W"))

        let older = sections[2]
        #expect(older.title == "Jun 14 to 20, 2026")
        #expect(older.entries.map(\.title) == ["Planning"])
        #expect(older.subtitle.hasPrefix("W"))
        #expect(!older.subtitle.contains("to"))

        // Newest week first.
        #expect(sections[0].id > sections[1].id)
        #expect(sections[1].id > sections[2].id)
    }

    @Test("search filters by title and platform, case-insensitively")
    func searchFilters() {
        let now = day(2026, 7, 15)

        let zoom = NotesBrowserModel.group(fixture(), matching: "zoom", now: now, calendar: cal)
        let zoomEntries = zoom.flatMap(\.entries)
        #expect(zoomEntries.count == 2)
        #expect(zoomEntries.allSatisfy { $0.platform == "Zoom" })

        let design = NotesBrowserModel.group(fixture(), matching: "design", now: now, calendar: cal)
        #expect(design.flatMap(\.entries).count == 1)

        let upper = NotesBrowserModel.group(fixture(), matching: "DESIGN", now: now, calendar: cal)
        #expect(upper.flatMap(\.entries).count == 1)

        let none = NotesBrowserModel.group(fixture(), matching: "nomatch", now: now, calendar: cal)
        #expect(none.isEmpty)
    }

    @Test("week range collapses month and year, and spans them when needed")
    func rangeFormatting() throws {
        // Cross-month week containing 2026-07-01.
        let crossMonth = try #require(cal.dateInterval(of: .weekOfYear, for: day(2026, 7, 1)))
        #expect(NotesBrowserModel.weekRangeString(crossMonth, calendar: cal) == "Jun 28 to Jul 4, 2026")

        // Cross-year week containing 2026-01-01.
        let crossYear = try #require(cal.dateInterval(of: .weekOfYear, for: day(2026, 1, 1)))
        #expect(NotesBrowserModel.weekRangeString(crossYear, calendar: cal) == "Dec 28, 2025 to Jan 3, 2026")

        // Same-month week collapses the leading month and single year.
        let sameMonth = try #require(cal.dateInterval(of: .weekOfYear, for: day(2026, 7, 15)))
        #expect(NotesBrowserModel.weekRangeString(sameMonth, calendar: cal) == "Jul 12 to 18, 2026")
    }

    @Test("This Week keeps only the current week's meetings")
    func filterThisWeek() {
        let now = day(2026, 7, 15)
        let kept = NotesBrowserModel.filter(fixture(), window: .thisWeek, now: now, calendar: cal)
        #expect(kept.map(\.title) == ["Design Review", "Standup"])
    }

    @Test("This Month keeps only the current month's meetings")
    func filterThisMonth() {
        let now = day(2026, 7, 15)
        let kept = NotesBrowserModel.filter(fixture(), window: .thisMonth, now: now, calendar: cal)
        #expect(kept.map(\.title) == ["Design Review", "Standup", "One on One"])
    }

    @Test("All keeps every meeting")
    func filterAllKeepsEverything() {
        let now = day(2026, 7, 15)
        let kept = NotesBrowserModel.filter(fixture(), window: .all, now: now, calendar: cal)
        #expect(kept == fixture())
    }

    @Test("The window filter composes with weekly grouping")
    func filterThenGroupDropsEmptyWeeks() {
        let now = day(2026, 7, 15)
        let windowed = NotesBrowserModel.filter(fixture(), window: .thisMonth, now: now, calendar: cal)
        let sections = NotesBrowserModel.group(windowed, now: now, calendar: cal)
        #expect(sections.map(\.title) == ["This Week", "Last Week"])
    }

    @Test("time windows have stable labels and picker order")
    func timeWindowLabelsAndOrder() {
        #expect(NoteTimeWindow.allCases.map(\.label) == ["This Week", "This Month", "All"])
    }
}
