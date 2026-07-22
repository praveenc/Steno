import Foundation

/// Formats and parses the leading `[yyyy-MM-dd'T'HH:mm:ss]` wall-clock stamp
/// that Steno prefixes to each transcript caption line.
///
/// The stamps let the meeting duration be read straight from the transcript
/// (the last stamp minus the first) instead of guessed from the file's
/// modification time, and they survive edits, merges, and a later
/// re-summarize. They carry no timezone: a duration is always the difference
/// between two stamps written by the same machine in one session, so the
/// offset cancels and the elapsed time is correct for any reader.
enum TranscriptTimestamp {
    /// Local wall-clock, no zone. Stable across render and parse so the
    /// round-trip delta is exact.
    static let format = "yyyy-MM-dd'T'HH:mm:ss"

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = format
        return f
    }()

    /// `[2026-07-21T13:33:09]` for a caption first seen at `date`.
    static func bracket(_ date: Date) -> String {
        "[\(formatter.string(from: date))]"
    }

    /// Parse a leading `[...]` stamp from a rendered line, or nil when the line
    /// has none (a legacy transcript, or a blank line).
    static func parseLeading<S: StringProtocol>(_ line: S) -> Date? {
        guard line.first == "[", let close = line.firstIndex(of: "]") else { return nil }
        let inner = line[line.index(after: line.startIndex)..<close]
        return formatter.date(from: String(inner))
    }

    /// The first and last parseable caption stamps in a transcript, or nil when
    /// no line carries one.
    static func span(in transcript: String) -> (first: Date, last: Date)? {
        var first: Date?
        var last: Date?
        for line in transcript.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let date = parseLeading(line) else { continue }
            if first == nil { first = date }
            last = date
        }
        guard let first, let last else { return nil }
        return (first, last)
    }

    /// Strip a leading `[...] ` stamp from every line, yielding the bare
    /// `Speaker: text` transcript the summarizer is tuned on. Lines without a
    /// stamp pass through unchanged.
    static func strip(_ transcript: String) -> String {
        transcript
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> Substring in
                guard line.first == "[", let close = line.firstIndex(of: "]") else { return line }
                var i = line.index(after: close)
                if i < line.endIndex, line[i] == " " { i = line.index(after: i) }
                return line[i...]
            }
            .joined(separator: "\n")
    }
}
