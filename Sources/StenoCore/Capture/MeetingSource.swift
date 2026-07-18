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
struct MeetingObservation: Equatable, Sendable {
    let platform: MeetingPlatform
    let meetingId: String
    /// Raw title from the source; may be a generic UI label or empty.
    let rawTitle: String
    /// The full transcript text currently visible in the meeting UI.
    let transcriptText: String

    init(platform: MeetingPlatform, meetingId: String, rawTitle: String, transcriptText: String) {
        self.platform = platform
        self.meetingId = meetingId
        self.rawTitle = rawTitle
        self.transcriptText = transcriptText
    }
}

/// Abstraction over the mechanism that observes an active meeting.
///
/// The production implementation traverses the macOS Accessibility tree; tests
/// use a fake. Keeping this boundary thin lets the session, diffing, filename,
/// and title logic stay pure and unit tested.
protocol MeetingSource {
    /// The current observation, or nil if no supported meeting is active.
    func currentObservation() -> MeetingObservation?
}
