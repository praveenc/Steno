import Foundation

/// Placeholder source used until the platform-specific Accessibility sources
/// (Zoom, WebEx, Slack) are implemented. Reports no active meeting.
struct NullMeetingSource: MeetingSource {
    func currentObservation() -> MeetingObservation? { nil }
}
