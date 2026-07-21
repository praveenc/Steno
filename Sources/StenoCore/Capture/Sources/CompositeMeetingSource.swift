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

    /// Running if any composed source's capture process is running, so a live
    /// Zoom share holds the session even when no observation is available.
    func isCaptureProcessRunning() -> Bool {
        sources.contains { $0.isCaptureProcessRunning() }
    }
}
