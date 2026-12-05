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
    /// Elapsed-since-join seconds parsed from the platform's connected-time
    /// timer, or nil when the timer is not shown. Monotonically increasing
    /// within one meeting and reset toward zero on a new join, so a decrease is
    /// a session-boundary signal even when the meeting id is empty.
    let connectedElapsed: Int?

    init(
        platform: MeetingPlatform,
        meetingId: String,
        rawTitle: String,
        captions: [CapturedLine],
        connectedElapsed: Int? = nil
    ) {
        self.platform = platform
        self.meetingId = meetingId
        self.rawTitle = rawTitle
        self.captions = captions
        self.connectedElapsed = connectedElapsed
    }

    /// Convenience for tests and callers that only have flat text: one caption
    /// line per non-empty text line, with no speaker.
    init(
        platform: MeetingPlatform,
        meetingId: String,
        rawTitle: String,
        transcriptText: String,
        connectedElapsed: Int? = nil
    ) {
        let lines = transcriptText
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { CapturedLine(text: $0) }
        self.init(
            platform: platform,
            meetingId: meetingId,
            rawTitle: rawTitle,
            captions: lines,
            connectedElapsed: connectedElapsed
        )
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

    /// Whether `platform`'s capture process is still running even when no
    /// observation is available. Lets the session coordinator hold a live
    /// meeting through a screen share (meeting UI unreachable but the app is
    /// alive) instead of finalizing on the short grace window. The question is
    /// asked for the platform of the active session: another platform's idle
    /// application must not keep a finished session open.
    func isCaptureProcessRunning(for platform: MeetingPlatform) -> Bool

    /// Record `platform`'s Accessibility tree for a meeting in which capture
    /// read no caption from any path. The engine calls it at most once per
    /// meeting; a source answers only for its own platform.
    func dumpDiagnostics(for platform: MeetingPlatform)
}

extension MeetingSource {
    /// Sources with no separate capture process (fakes, non-Zoom platforms)
    /// report false, preserving the short grace-window behavior.
    func isCaptureProcessRunning(for platform: MeetingPlatform) -> Bool { false }

    func dumpDiagnostics(for platform: MeetingPlatform) {}
}
