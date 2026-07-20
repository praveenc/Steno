import Foundation
import Observation

/// One recorded meeting as shown in the Notes browser. Derived from a transcript
/// file name and its current summary status.
struct NoteEntry: Identifiable, Equatable, Sendable {
    let transcriptURL: URL
    let title: String
    let platform: String
    let date: Date
    let hasSummary: Bool

    var id: URL { transcriptURL }
}

/// One weekly group of meetings in the Notes browser. `title` is a relative
/// label ("This Week") or a date range; `subtitle` carries the week number and,
/// for the relative weeks, the date range as well.
struct NoteSection: Identifiable, Equatable, Sendable {
    /// The week's start instant. Stable and sortable, so it doubles as the id.
    let id: Date
    let title: String
    let subtitle: String
    let interval: DateInterval
    let entries: [NoteEntry]
}

/// Backs the Notes surface. Lists recorded transcripts, derives a row from each
/// file name, reports whether a summary exists, and can summarize or locate any
/// of them. Summarization and summary status both go through one shared
/// `SummarizationCoordinator`, so the browser and the pipeline never disagree
/// about where summaries live.
@MainActor
@Observable
final class NotesBrowserModel {
    private(set) var entries: [NoteEntry] = []

    let coordinator: SummarizationCoordinator
    private let transcriptsDirectory: URL
    private let fileManager: FileManager

    init(
        transcriptsDirectory: URL,
        coordinator: SummarizationCoordinator,
        fileManager: FileManager = .default
    ) {
        self.transcriptsDirectory = transcriptsDirectory
        self.coordinator = coordinator
        self.fileManager = fileManager
    }

    /// Wire the default transcripts directory and a default coordinator.
    static func makeDefault() -> NotesBrowserModel {
        let transcripts = (try? TranscriptStore.defaultDirectory())
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
                .appendingPathComponent("Steno/transcripts", isDirectory: true)
        return NotesBrowserModel(
            transcriptsDirectory: transcripts,
            coordinator: .makeDefault()
        )
    }

    /// Recompute the list and each row's summary status from disk. A missing
    /// transcripts directory yields an empty list rather than an error.
    func refresh() {
        guard let items = try? fileManager.contentsOfDirectory(
            at: transcriptsDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else {
            entries = []
            return
        }
        entries = items
            .filter { $0.pathExtension == "txt" }
            .map { url in
                let context = MeetingContext.fromTranscript(url, fileManager: fileManager)
                let hasSummary = coordinator.hasSummary(forTranscript: url)
                return NoteEntry(
                    transcriptURL: url,
                    title: displayTitle(for: url, context: context, hasSummary: hasSummary),
                    platform: context.platform,
                    date: context.date,
                    hasSummary: hasSummary
                )
            }
            .sorted { $0.date > $1.date }
    }

    /// The title to show for a meeting. When a summary exists and carries a
    /// usable generated title, that title wins over the file-derived identifier,
    /// which is typically an opaque meeting id. Otherwise the file-derived title
    /// (or "Untitled meeting") stands.
    private func displayTitle(for transcript: URL, context: MeetingContext, hasSummary: Bool) -> String {
        guard hasSummary else { return context.title }
        let summary = coordinator.summaryURL(forTranscript: transcript)
        return Self.generatedTitle(fromSummaryAt: summary, fileManager: fileManager) ?? context.title
    }

    /// Summarize (or re-summarize) one meeting through the shared pipeline, then
    /// refresh so the row reflects the new status. Awaiting the serialized entry
    /// keeps summarization single-flight.
    func summarize(_ entry: NoteEntry) async {
        await coordinator.summarize(
            url: entry.transcriptURL,
            context: .fromTranscript(entry.transcriptURL, fileManager: fileManager)
        )
        refresh()
    }

    /// The summary file URL for a meeting, resolved through the coordinator.
    func summaryURL(for entry: NoteEntry) -> URL {
        coordinator.summaryURL(forTranscript: entry.transcriptURL)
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
                interval: interval,
                entries: weekEntries
            )
        }
    }

    /// Weekly sections for the model's current entries.
    func sections(
        matching query: String = "",
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [NoteSection] {
        Self.group(entries, matching: query, now: now, calendar: calendar)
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
    /// Read the generated title from a rendered summary file: the text of its
    /// first level-one Markdown heading. Returns nil when the file cannot be
    /// read, has no heading, or the heading is empty or a generic label, so the
    /// caller keeps the file-derived title instead.
    nonisolated static func generatedTitle(
        fromSummaryAt url: URL,
        fileManager: FileManager = .default
    ) -> String? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return generatedTitle(fromMarkdown: text)
    }

    /// Pure title extraction from summary Markdown, split out for tests. A
    /// rendered summary always leads with its H1 title, so the first non-empty
    /// line must be that heading; anything else means there is no usable title.
    nonisolated static func generatedTitle(fromMarkdown markdown: String) -> String? {
        for rawLine in markdown.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            guard line.hasPrefix("# ") else { return nil }
            let title = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            guard !title.isEmpty else { return nil }
            let cleaned = TitleHygiene.clean(title)
            return cleaned == TitleHygiene.fallback ? nil : cleaned
        }
        return nil
    }
}
