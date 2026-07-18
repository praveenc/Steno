import Foundation

/// One caption line read from a meeting UI: an optional speaker and the text.
/// Steno writes plain transcript lines, so the speaker is folded into the
/// rendered line rather than stored structurally.
struct CapturedLine: Equatable, Sendable {
    var speaker: String
    var text: String

    init(speaker: String = "", text: String) {
        self.speaker = speaker
        self.text = text
    }

    /// "Speaker: text", or just "text" when the speaker is unknown.
    var rendered: String {
        let s = speaker.trimmingCharacters(in: .whitespaces)
        let t = text.trimmingCharacters(in: .whitespaces)
        return s.isEmpty ? t : "\(s): \(t)"
    }
}

/// Render caption lines into a single transcript-text blob. Empty rendered
/// lines are dropped so blank captions never leave stray newlines.
func renderTranscript(_ lines: [CapturedLine]) -> String {
    lines.map(\.rendered).filter { !$0.isEmpty }.joined(separator: "\n")
}
