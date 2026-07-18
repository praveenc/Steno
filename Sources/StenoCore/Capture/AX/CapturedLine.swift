import Foundation

/// One caption line read from a meeting UI: an optional speaker and the text.
/// Steno writes plain transcript lines, so the speaker is folded into the
/// rendered line rather than stored structurally.
struct CapturedLine: Equatable {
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

/// Render caption lines into the single transcript-text blob that a
/// MeetingObservation carries. The TranscriptAccumulator then diffs this blob
/// against the prior poll and appends only newly appeared lines.
func renderTranscript(_ lines: [CapturedLine]) -> String {
    lines.map(\.rendered).filter { !$0.isEmpty }.joined(separator: "\n")
}
