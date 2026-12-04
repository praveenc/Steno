import Foundation
import Observation

/// One recorded meeting as shown in the Notes browser. Derived from a transcript
/// file name and its current summary status.
struct NoteEntry: Identifiable, Equatable, Sendable {
    let transcriptURL: URL
    var title: String
    let platform: String
    let date: Date
    let hasSummary: Bool
    /// True for the meeting Steno is recording: it cannot be summarized yet.
    var isRecording = false
    /// The meeting's wall-clock length when it can be derived, else nil (the
    /// start is unknown, or the transcript has no later write to bound it).
    let duration: TimeInterval?

    init(
        transcriptURL: URL,
        title: String,
        platform: String,
        date: Date,
        hasSummary: Bool,
        duration: TimeInterval? = nil
    ) {
        self.transcriptURL = transcriptURL
        self.title = title
        self.platform = platform
        self.date = date
        self.hasSummary = hasSummary
        self.duration = duration
    }

    var id: URL { transcriptURL }
    var summaryStatusLabel: String {
        isRecording ? "Recording" : hasSummary ? "Summary ready" : "No summary yet"
    }
    var primaryActionLabel: String {
        isRecording ? "Recording" : hasSummary ? "Open Summary" : "Summarize"
    }
    /// Whether summarizing is offered: never while the meeting is being recorded.
    var canSummarize: Bool { !isRecording }
}

/// One weekly group of meetings in the Notes browser. `title` is a relative
/// label ("This Week") or a date range; `subtitle` carries the week number and,
/// for the relative weeks, the date range as well.
struct NoteSection: Identifiable, Equatable, Sendable {
    /// The week's start instant. Stable and sortable, so it doubles as the id.
    let id: Date
    let title: String
    let subtitle: String
    let entries: [NoteEntry]
}

/// A time window for narrowing the Notes list, so it stays navigable as meetings
/// accumulate. `all` keeps every meeting; the others keep only meetings in the
/// calendar week or month containing the reference instant.
enum NoteTimeWindow: String, CaseIterable, Identifiable, Sendable {
    case thisWeek
    case thisMonth
    case all

    var id: String { rawValue }
}

/// Backs the meeting list. Lists recorded transcripts, derives a row from each
/// file name, reports whether a summary exists, and can summarize or locate any
/// of them. Summarization and summary status both go through one shared
/// `SummarizationCoordinator`, so the browser and the pipeline never disagree
/// about where summaries live.
@MainActor
@Observable
final class NotesBrowserModel {
    /// The meeting being recorded, as the list should show it.
    struct Recording: Equatable {
        let url: URL
        let title: String
    }

    /// The scanned meetings, with the one being recorded marked and titled from
    /// its live session. Marked here rather than in the scan, so the row changes
    /// the moment recording starts or stops, without a rescan.
    var entries: [NoteEntry] {
        guard let recording = recordingProvider() else { return scanned }
        return scanned.map { entry in
            guard SummarizationCoordinator.sameFile(entry.transcriptURL, recording.url) else { return entry }
            var live = entry
            live.isRecording = true
            if TitleHygiene.isReal(recording.title) { live.title = recording.title }
            return live
        }
    }
    private var scanned: [NoteEntry] = []
    /// The meeting being recorded, or nil. The app reads it from the capture
    /// engine, so `entries` tracks the engine through Observation.
    @ObservationIgnored var recordingProvider: () -> Recording? = { nil }
    /// The current notes keyed by transcript filename, refreshed from the
    /// coordinator each `refresh()`. Backs status, title, and opening.
    private var noteIndex: [String: SummaryStore.NoteRef] = [:]

    /// Which meetings the list shows: every one, or only those with no summary.
    /// The stats strip's Meetings and No summary figures choose it; the figures
    /// themselves always count the whole selection.
    enum ListScope: Equatable {
        case all, noSummary

        /// The sections this scope lists, dropping weeks it leaves empty.
        func apply(to sections: [NoteSection]) -> [NoteSection] {
            guard self == .noSummary else { return sections }
            return sections.compactMap { section in
                let entries = section.entries.filter { !$0.hasSummary && !$0.isRecording }
                guard !entries.isEmpty else { return nil }
                return NoteSection(id: section.id, title: section.title, subtitle: section.subtitle, entries: entries)
            }
        }
    }

    var listScope = ListScope.all

    /// A sidebar choice (All Meetings, This Week, This Month) is a fresh look
    /// at that window, so it shows every meeting in it.
    func libraryWindowChanged() { listScope = .all }

    let coordinator: SummarizationCoordinator
    private let transcriptsDirectory: URL

    init(
        transcriptsDirectory: URL,
        coordinator: SummarizationCoordinator
    ) {
        self.transcriptsDirectory = transcriptsDirectory
        self.coordinator = coordinator
    }

    /// Recompute the list and each row's summary status from disk. A missing
    /// transcripts directory yields an empty list rather than an error.
    ///
    /// The scan reads every note file and, for any transcript without a persisted
    /// duration, the transcript body, so its cost grows with the size of the
    /// user's archive. Both the note index and the transcript scan therefore run
    /// off the main actor and only the finished result is assigned here. The index and the entries are assigned from one
    /// scan, so a row's title and summary status can never come from different
    /// passes over the directories.
    func refresh() async {
        let directory = transcriptsDirectory
        let store = coordinator.notesStore()
        // `FileManager.default` is referenced inside the closure rather than
        // captured: `FileManager` is not `Sendable`, and the shared instance is
        // documented safe to use from several threads.
        let (notes, scanned) = await Task.detached {
            let notes = store.index()
            return (notes, Self.scan(transcriptsDirectory: directory, noteIndex: notes))
        }.value
        noteIndex = notes
        self.scanned = scanned
    }

    /// Build the entry list for a transcripts directory against an already-read
    /// note index. Pure with respect to actor state, so it runs off the main actor
    /// and is testable directly.
    nonisolated static func scan(
        transcriptsDirectory: URL,
        noteIndex: [String: SummaryStore.NoteRef],
        fileManager: FileManager = .default
    ) -> [NoteEntry] {
        guard let items = try? fileManager.contentsOfDirectory(
            at: transcriptsDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else {
            return []
        }
        return items
            .filter { $0.pathExtension == "txt" }
            .map { url in
                let context = MeetingContext.fromTranscript(url, fileManager: fileManager)
                // The note's own title (frontmatter or H1) wins over the opaque
                // file-derived id; the file id stands when there is no note.
                let ref = noteIndex[url.lastPathComponent]
                return NoteEntry(
                    transcriptURL: url,
                    title: ref?.title ?? context.title,
                    platform: context.platform,
                    date: context.date,
                    hasSummary: ref != nil,
                    duration: context.duration
                )
            }
            .sorted { $0.date > $1.date }
    }

    /// Summarize (or re-summarize) one meeting through the shared pipeline.
    /// Awaiting the serialized entry keeps summarization single-flight. The list
    /// is not refreshed here: the shell observes the coordinator's terminal
    /// status and refreshes once for every run, including this one, so refreshing
    /// here as well would scan the directories twice for one user action.
    func summarize(_ entry: NoteEntry) async {
        await coordinator.summarize(
            url: entry.transcriptURL,
            context: .fromTranscript(entry.transcriptURL)
        )
    }

    /// The note file URL for a meeting from the current index, or nil when no
    /// note exists yet.
    func noteURL(for entry: NoteEntry) -> URL? {
        noteIndex[entry.transcriptURL.lastPathComponent]?.url
    }
}


extension NotesBrowserModel {
    /// Group entries into weekly sections. Pure and deterministic given a
    /// calendar and a reference `now`, so it is unit tested without files or a
    /// live clock. Filtering keeps entries whose title or platform contains the
    /// query, case-insensitively. Sections are newest week first; within a week
    /// entries keep the order they arrive in, which is most recent first.
    nonisolated static func group(
        _ entries: [NoteEntry],
        matching query: String = "",
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [NoteSection] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = needle.isEmpty ? entries : entries.filter {
            $0.title.lowercased().contains(needle) || $0.platform.lowercased().contains(needle)
        }

        var order: [Date] = []
        var buckets: [Date: [NoteEntry]] = [:]
        for entry in filtered {
            guard let interval = calendar.dateInterval(of: .weekOfYear, for: entry.date) else { continue }
            if buckets[interval.start] == nil { order.append(interval.start) }
            buckets[interval.start, default: []].append(entry)
        }

        let thisWeekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start
        let lastWeekStart = thisWeekStart.flatMap {
            calendar.date(byAdding: .weekOfYear, value: -1, to: $0)
        }

        return order.sorted(by: >).compactMap { start -> NoteSection? in
            guard let weekEntries = buckets[start],
                  let interval = calendar.dateInterval(of: .weekOfYear, for: start) else { return nil }
            let weekNumber = calendar.component(.weekOfYear, from: start)
            let range = weekRangeString(interval, calendar: calendar)
            let title: String
            let subtitle: String
            if let t = thisWeekStart, start == t {
                title = "This Week"
                subtitle = "\(range) \u{2022} W\(weekNumber)"
            } else if let l = lastWeekStart, start == l {
                title = "Last Week"
                subtitle = "\(range) \u{2022} W\(weekNumber)"
            } else {
                title = range
                subtitle = "W\(weekNumber)"
            }
            return NoteSection(
                id: start,
                title: title,
                subtitle: subtitle,
                entries: weekEntries
            )
        }
    }

    /// Keep only entries whose date falls in `window`, relative to `now`. Pure and
    /// deterministic given a calendar and reference `now`, so it is unit tested
    /// without files or a live clock. `all` keeps every entry; the week and month
    /// windows use half-open calendar intervals, so a meeting at a boundary lands
    /// in exactly one window.
    nonisolated static func filter(
        _ entries: [NoteEntry],
        window: NoteTimeWindow,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [NoteEntry] {
        let unit: Calendar.Component
        switch window {
        case .all: return entries
        case .thisWeek: unit = .weekOfYear
        case .thisMonth: unit = .month
        }
        guard let interval = calendar.dateInterval(of: unit, for: now) else { return entries }
        return entries.filter { interval.contains($0.date) }
    }

    /// Weekly sections for the model's current entries, narrowed to `window` and
    /// filtered by `query`. The window filter runs before the weekly grouping and
    /// search, so counts and sections reflect only the shown meetings.
    func sections(
        matching query: String = "",
        window: NoteTimeWindow = .all,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [NoteSection] {
        let windowed = Self.filter(entries, window: window, now: now, calendar: calendar)
        return Self.group(windowed, matching: query, now: now, calendar: calendar)
    }

    /// A human date range for a week, for example "Jul 12 to 18, 2026". The month
    /// and year are collapsed when the whole week shares them. Formatting uses the
    /// injected calendar's locale, calendar, and time zone, so it is deterministic
    /// in tests and follows the user's locale in production.
    nonisolated static func weekRangeString(_ interval: DateInterval, calendar: Calendar) -> String {
        let start = interval.start
        let last = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
        let base = Date.FormatStyle(
            locale: calendar.locale ?? .current,
            calendar: calendar,
            timeZone: calendar.timeZone
        )
        let startMonthDay = start.formatted(base.month(.abbreviated).day())
        let endYear = last.formatted(base.year())
        if calendar.isDate(start, equalTo: last, toGranularity: .month) {
            let endDay = last.formatted(base.day())
            return "\(startMonthDay) to \(endDay), \(endYear)"
        } else if calendar.isDate(start, equalTo: last, toGranularity: .year) {
            let endMonthDay = last.formatted(base.month(.abbreviated).day())
            return "\(startMonthDay) to \(endMonthDay), \(endYear)"
        } else {
            let startYear = start.formatted(base.year())
            let endMonthDay = last.formatted(base.month(.abbreviated).day())
            return "\(startMonthDay), \(startYear) to \(endMonthDay), \(endYear)"
        }
    }
}


extension NotesBrowserModel {
    /// A compact, human duration label for a meeting length, or nil when there
    /// is nothing meaningful to show (a non-finite or sub-second span). Under a
    /// minute shows seconds ("45s"); under an hour, whole minutes ("12m"); an
    /// hour or more, hours and minutes ("1h 05m", or "2h" on the hour). Pure and
    /// nonisolated so it is unit tested without a view.
    nonisolated static func durationLabel(_ interval: TimeInterval) -> String? {
        guard interval.isFinite, interval >= 1 else { return nil }
        let total = Int(interval.rounded())
        if total < 60 { return "\(total)s" }
        let minutes = total / 60
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        let remainder = minutes % 60
        return remainder == 0
            ? "\(hours)h"
            : String(format: "%dh %02dm", hours, remainder)
    }
}

/// Headline numbers for a set of meetings: how many, how long in total and on
/// average, and how many still lack a summary.
struct NoteStats: Equatable, Sendable {
    let count: Int
    /// Sum of the known durations; meetings with no derivable length add nothing.
    let totalDuration: TimeInterval
    /// Mean over the meetings with a known duration, or nil when none has one.
    let averageDuration: TimeInterval?
    let unsummarized: Int
}

extension NotesBrowserModel {
    /// The stats for `entries`. Pure and nonisolated so it is unit tested
    /// without a view.
    nonisolated static func stats(for entries: [NoteEntry]) -> NoteStats {
        let durations = entries.compactMap(\.duration).filter { $0.isFinite && $0 > 0 }
        let total = durations.reduce(0, +)
        return NoteStats(
            count: entries.count,
            totalDuration: total,
            averageDuration: durations.isEmpty ? nil : total / Double(durations.count),
            unsummarized: entries.count { !$0.hasSummary && !$0.isRecording }
        )
    }
}
