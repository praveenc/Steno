import Foundation

/// One caption line read from a meeting UI: an optional speaker, the text, and
/// the wall-clock time the line was first captured.
///
/// Steno writes plain transcript lines, so the speaker is folded into the
/// rendered line rather than stored structurally. The timestamp, when present,
/// is rendered as a leading `[yyyy-MM-dd'T'HH:mm:ss]` bracket so the meeting
/// duration can be read from the transcript instead of guessed from the file's
/// modification time. It is assigned by the accumulator at capture time; a line
/// built from a bare UI read carries none.
struct CapturedLine: Equatable, Sendable {
    var speaker: String
    var text: String
    var timestamp: Date?

    init(speaker: String = "", text: String, timestamp: Date? = nil) {
        self.speaker = speaker
        self.text = text
        self.timestamp = timestamp
    }

    /// "Speaker: text", or just "text" when the speaker is unknown, prefixed
    /// with a `[timestamp]` bracket when one is set. An empty body renders as
    /// the empty string so blank captions leave no stray line.
    var rendered: String {
        let s = speaker.trimmingCharacters(in: .whitespaces)
        let t = text.trimmingCharacters(in: .whitespaces)
        let body = s.isEmpty ? t : "\(s): \(t)"
        guard !body.isEmpty else { return "" }
        guard let timestamp else { return body }
        return "\(TranscriptTimestamp.bracket(timestamp)) \(body)"
    }
}

/// Render caption lines into a single transcript-text blob. Empty rendered
/// lines are dropped so blank captions never leave stray newlines.
func renderTranscript(_ lines: [CapturedLine]) -> String {
    lines.map(\.rendered).filter { !$0.isEmpty }.joined(separator: "\n")
}
