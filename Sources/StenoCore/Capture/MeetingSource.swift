import Foundation

/// A meeting platform Steno can capture from.
enum MeetingPlatform: String, CaseIterable, Sendable {
    case zoom
    case webex
    case slack

    /// Human-facing name, also used as the platform token in transcript filenames.
    var displayName: String {
        switch self {
        case .zoom: "Zoom"
        case .webex: "WebEx"
        case .slack: "Slack"
        }
    }
}

/// A snapshot of the active meeting as observed from a source at one poll.
///
/// `meetingId` may be empty when the source cannot derive a stable identifier;
/// the session coordinator treats an empty id as a continuation, never a switch.
///
/// `captions` is the ordered set of caption lines currently VISIBLE in the
/// meeting UI (a rolling window, not the whole meeting). The last line is
/// typically the one the platform is still editing in place as the speaker
/// talks; the accumulator collapses that progressive growth into a single line.
struct MeetingObservation: Equatable, Sendable {
    let platform: MeetingPlatform
    let meetingId: String
    /// Raw title from the source; may be a generic UI label or empty.
    let rawTitle: String
    /// Ordered caption lines currently visible in the meeting UI.
    let captions: [CapturedLine]

    init(platform: MeetingPlatform, meetingId: String, rawTitle: String, captions: [CapturedLine]) {
        self.platform = platform
        self.meetingId = meetingId
        self.rawTitle = rawTitle
        self.captions = captions
    }

    /// Convenience for tests and callers that only have flat text: one caption
    /// line per non-empty text line, with no speaker.
    init(platform: MeetingPlatform, meetingId: String, rawTitle: String, transcriptText: String) {
        let lines = transcriptText
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { CapturedLine(text: $0) }
        self.init(platform: platform, meetingId: meetingId, rawTitle: rawTitle, captions: lines)
    }

    /// The visible captions rendered as plain transcript text, for display.
    var transcriptText: String { renderTranscript(captions) }
}

/// Abstraction over the mechanism that observes an active meeting.
///
/// The production implementation traverses the macOS Accessibility tree; tests
/// use a fake. Keeping this boundary thin lets the session, diffing, filename,
/// and title logic stay pure and unit tested.
protocol MeetingSource {
    /// The current observation, or nil if no supported meeting is active.
    func currentObservation() -> MeetingObservation?

    /// Whether the underlying capture process is still running even when no
    /// observation is available. Lets the session coordinator hold a live
    /// meeting through a screen share (meeting UI unreachable but the app is
    /// alive) instead of finalizing on the short grace window.
    func isCaptureProcessRunning() -> Bool
}

extension MeetingSource {
    /// Sources with no separate capture process (fakes, non-Zoom platforms)
    /// report false, preserving the short grace-window behavior.
    func isCaptureProcessRunning() -> Bool { false }
}
