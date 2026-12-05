import Foundation

/// Probes each platform source in order and returns the first active meeting.
/// Zoom is checked first (most common), then WebEx, then Slack. Only one
/// meeting is captured at a time; the SessionCoordinator handles switching if
/// the active platform changes.
struct CompositeMeetingSource: MeetingSource {
    let sources: [MeetingSource]

    init(sources: [MeetingSource] = [
        ZoomMeetingSource(),
        WebexMeetingSource(),
        SlackMeetingSource(),
    ]) {
        self.sources = sources
    }

    func currentObservation() -> MeetingObservation? {
        for source in sources {
            if let observation = source.currentObservation() { return observation }
        }
        return nil
    }

    /// Running if the composed source for `platform` reports its process running,
    /// so a live Zoom share holds a Zoom session even when no observation is
    /// available. Each source answers only for its own platform, so an idle
    /// Zoom app cannot hold a finished WebEx or Slack session open.
    func isCaptureProcessRunning(for platform: MeetingPlatform) -> Bool {
        sources.contains { $0.isCaptureProcessRunning(for: platform) }
    }

    func dumpDiagnostics(for platform: MeetingPlatform) {
        for source in sources { source.dumpDiagnostics(for: platform) }
    }

    func resetMeetingState(startedAt: Date) {
        for source in sources { source.resetMeetingState(startedAt: startedAt) }
    }
}
