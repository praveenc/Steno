import Foundation

/// Produces a safe display title from a raw Accessibility label.
///
/// The prior tool frequently surfaced generic labels such as "Meeting, selected".
/// Steno never persists those; it falls back to a safe default instead.
enum TitleHygiene {
    static let fallback = "Untitled meeting"

    /// Generic UI strings that must never be used as a meeting title (lowercased).
    /// The WebEx entries are window chrome: WebEx 46.9 moves a live call
    /// between its subject-titled main window and its multitasking floating
    /// window, and taking the floating window's title as a subject made every
    /// move a title switch (one call became four transcripts on 2026-10-02).
    private static let junk: Set<String> = [
        "meeting",
        "meeting, selected",
        "screen share preview",
        "zoom meeting",
        "webex meeting",
        "webex",
        "webex multitasking floating window",
        "untitled",
        "no title"
    ]

    static func clean(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return fallback }
        if junk.contains(trimmed.lowercased()) { return fallback }
        if isScreenShareView(trimmed) { return fallback }
        return trimmed
    }

    /// Zoom's screen-share view tab, "<name>'s screen" plus ", selected" when
    /// it is the active tab (the name may be truncated, "Rodolfo Rodriguez...").
    /// It sits beside the meeting's own title in the tree and names a view, not
    /// the meeting; read as a title, every flip between it and the topic split
    /// one call (24 transcripts on 2026-10-27).
    private static func isScreenShareView(_ title: String) -> Bool {
        var label = title.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        if label.hasSuffix(", selected") { label.removeLast(", selected".count) }
        return label.hasSuffix("'s screen")
    }

    /// Whether a cleaned title is a real meeting title rather than the fallback.
    /// Used to decide when a captured title should override an AI-generated one.
    static func isReal(_ title: String) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed != fallback
    }

    /// Remove any leading Markdown blockquote markers (">", each optionally
    /// followed by a space, possibly repeated) from a line. A model sometimes
    /// wraps its title heading in a blockquote ("> # Title"); stripping the
    /// marker lets that line be recognized as the heading it is. A line without
    /// a marker is returned unchanged.
    static func stripBlockquoteMarker(_ line: String) -> String {
        var s = Substring(line)
        while s.first == ">" {
            s = s.dropFirst()
            if s.first == " " { s = s.dropFirst() }
        }
        return String(s)
    }
}
