import Foundation
@testable import StenoCore

// Flat-text conveniences for capture tests. Production reads structured
// caption lines, so these live in the test target.

/// One caption line per non-empty text line, with no speaker.
private func flatLines(_ text: String) -> [CapturedLine] {
    text.split(separator: "\n", omittingEmptySubsequences: false)
        .map { $0.trimmingCharacters(in: .whitespaces) }
        .filter { !$0.isEmpty }
        .map { CapturedLine(text: $0) }
}

extension MeetingObservation {
    init(
        platform: MeetingPlatform,
        meetingId: String,
        rawTitle: String,
        transcriptText: String,
        connectedElapsed: Int? = nil
    ) {
        self.init(
            platform: platform,
            meetingId: meetingId,
            rawTitle: rawTitle,
            captions: flatLines(transcriptText),
            connectedElapsed: connectedElapsed
        )
    }
}

extension TranscriptAccumulator {
    @discardableResult
    mutating func ingest(visibleText: String, now: Date = Date()) -> [CapturedLine] {
        ingest(visible: flatLines(visibleText), now: now)
    }
}

/// A source whose current observation a test sets directly.
final class SwitchableMeetingSource: MeetingSource {
    var observation: MeetingObservation?
    func currentObservation() -> MeetingObservation? { observation }
}

/// Whether `engine` holds a meeting that went away for exactly `seconds`: still
/// capturing at `seconds`, ended one second later. Measures the live grace
/// window through the engine's real ticks.
@MainActor
func holdsGrace(_ engine: CaptureEngine, source: SwitchableMeetingSource, seconds: TimeInterval) -> Bool {
    let start = Date(timeIntervalSinceReferenceDate: 9_000_000)
    source.observation = MeetingObservation(platform: .zoom, meetingId: "grace", rawTitle: "Grace", captions: [])
    engine.tick(now: start)
    source.observation = nil
    engine.tick(now: start.addingTimeInterval(seconds))
    let heldAtGrace = engine.phase == .capturing
    engine.tick(now: start.addingTimeInterval(seconds + 1))
    return heldAtGrace && engine.phase == .idle
}
