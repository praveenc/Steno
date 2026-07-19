import Foundation

/// Builds and parses the per-session transcript filename.
///
/// Convention: `{Platform}_{meetingId}_{YYYY-MM-DD_HH-MM-SS}.txt`, where the
/// timestamp is the session start. Sortable and self-describing so a later
/// processing stage can find, order, and derive context from the files.
enum TranscriptFileName {
    static func make(
        platform: MeetingPlatform,
        meetingId: String,
        start: Date,
        calendar: Calendar = .current
    ) -> String {
        let id = sanitize(meetingId.isEmpty ? "unknown" : meetingId)
        return "\(platform.displayName)_\(id)_\(timestamp(start, calendar: calendar)).txt"
    }

    static func timestamp(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(
            format: "%04d-%02d-%02d_%02d-%02d-%02d",
            c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0, c.second ?? 0
        )
    }

    /// The pieces recovered from a transcript filename.
    struct Parsed: Equatable {
        let platform: String
        let meetingId: String
        let start: Date?
    }

    /// Parse a filename back into its parts. The platform token and meeting id
    /// never contain an underscore (the id is sanitized), so the last two
    /// underscore-separated tokens are always the date and time.
    static func parse(_ fileName: String, calendar: Calendar = .current) -> Parsed? {
        let stem = (fileName as NSString).deletingPathExtension
        let parts = stem.components(separatedBy: "_")
        guard parts.count >= 4 else { return nil }
        let platform = parts[0]
        let meetingId = parts[1]
        let dateToken = parts[parts.count - 2]
        let timeToken = parts[parts.count - 1]
        let start = date(dateToken: dateToken, timeToken: timeToken, calendar: calendar)
        return Parsed(platform: platform, meetingId: meetingId, start: start)
    }

    private static func date(dateToken: String, timeToken: String, calendar: Calendar) -> Date? {
        let d = dateToken.components(separatedBy: "-")
        let t = timeToken.components(separatedBy: "-")
        guard d.count == 3, t.count == 3,
              let year = Int(d[0]), let month = Int(d[1]), let day = Int(d[2]),
              let hour = Int(t[0]), let minute = Int(t[1]), let second = Int(t[2]) else {
            return nil
        }
        var comps = DateComponents()
        comps.year = year; comps.month = month; comps.day = day
        comps.hour = hour; comps.minute = minute; comps.second = second
        return calendar.date(from: comps)
    }

    /// Replace filesystem-hostile characters so the id is path safe.
    private static func sanitize(_ s: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-"))
        let mapped = s.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        return String(mapped)
    }
}
