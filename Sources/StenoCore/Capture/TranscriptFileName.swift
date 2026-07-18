import Foundation

/// Builds the per-session transcript filename.
///
/// Convention: `{Platform}_{meetingId}_{YYYY-MM-DD_HH-MM-SS}.txt`, where the
/// timestamp is the session start. Sortable and self-describing so a later
/// processing stage can find and order the files.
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

    /// Replace filesystem-hostile characters so the id is path safe.
    private static func sanitize(_ s: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-"))
        let mapped = s.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        return String(mapped)
    }
}
