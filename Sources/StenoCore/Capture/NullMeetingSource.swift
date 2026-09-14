import Foundation

/// A source that never reports a meeting. The test double for an engine that
/// needs a source but no observations: the render tests and the shell tests use
/// it so the capture engine can be constructed and driven with nothing to
/// capture. Production uses `CompositeMeetingSource`.
struct NullMeetingSource: MeetingSource {
    func currentObservation() -> MeetingObservation? { nil }
}
