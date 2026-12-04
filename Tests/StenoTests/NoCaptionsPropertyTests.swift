import Foundation
import Testing
@testable import StenoCore

// 2026-12-03 11:57:44 to 11:59:49: a Slack huddle was detected (the Slack
// diagnostic was written at 11:58:51) but Slack never turned captions on (its
// log has no "huddles-captions-turned-on" that day, unlike all three earlier
// huddles). With no lines, the session ended silently and its empty file was
// removed, so the call left no trace and nothing said why.

/// Records the no-captions warnings the engine posts.
final class WarningSpy: CaptureNotifying, @unchecked Sendable {
    private(set) var warnings: [(title: String, platform: String)] = []
    func prepare() {}
    func recordingStarted(title: String, platform: String) {}
    func transcriptSaved(title: String, lineCount: Int, fileURL: URL) {}
    func captionsMissing(title: String, platform: String) { warnings.append((title, platform)) }
}

@MainActor
@Suite("No captions in a live meeting (properties)")
struct NoCaptionsPropertyTests {
    // 60 seeds: each tick writes a transcript file, and the suite holds the main
    // actor that other suites' timeouts also wait on.
    static let seeds: [UInt64] = Array(1...60)
    static let t0 = Date(timeIntervalSinceReferenceDate: 7_000_000)

    func observation(_ platform: MeetingPlatform, lines: Int) -> MeetingObservation {
        MeetingObservation(
            platform: platform, meetingId: "", rawTitle: "Huddle: Saba Nasserzadeh",
            captions: (0..<lines).map { CapturedLine(speaker: "Saba Nasserzadeh", text: "line \($0) of the call") }
        )
    }

    func engine(_ queue: [MeetingObservation?], spy: WarningSpy) -> CaptureEngine {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("StenoNoCaptions-\(UUID().uuidString)")
        return CaptureEngine(
            source: FakeMeetingSource(queue),
            store: TranscriptStore(directory: dir),
            authorizer: AlwaysTrustedAuthorizer(),
            notifier: spy,
            graceWindow: 15
        )
    }

    @Test("A meeting with no captions past the limit warns once and shows it")
    func warnsOnce() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let platform = MeetingPlatform.allCases.randomElement(using: &rng)!
            let polls = Int.random(in: 11...24, using: &rng)   // 16.5 to 36 seconds at 1.5 s
            let spy = WarningSpy()
            let eng = engine(Array(repeating: observation(platform, lines: 0), count: polls), spy: spy)
            var shown = false
            for i in 0..<polls {
                let now = Self.t0.addingTimeInterval(Double(i) * 1.5)
                eng.tick(now: now)
                let elapsed = now.timeIntervalSince(Self.t0)
                #expect(eng.captionsMissing == (elapsed >= CaptureEngine.noCaptionsAfter), "seed \(seed) poll \(i)")
                shown = shown || eng.captionsMissing
            }
            #expect(shown, "seed \(seed)")
            #expect(spy.warnings.count == 1, "seed \(seed): \(spy.warnings.count) warnings")
            #expect(spy.warnings.first?.platform == platform.displayName, "seed \(seed)")
        }
    }

    @Test("A meeting whose captions arrive before the limit never warns")
    func noWarningWithCaptions() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let platform = MeetingPlatform.allCases.randomElement(using: &rng)!
            let silent = Int.random(in: 0...8, using: &rng)   // under 13.5 seconds
            let talking = Int.random(in: 1...12, using: &rng)
            let queue = Array(repeating: observation(platform, lines: 0), count: silent)
                + (1...talking).map { observation(platform, lines: $0) }
            let spy = WarningSpy()
            let eng = engine(queue, spy: spy)
            for i in 0..<queue.count {
                eng.tick(now: Self.t0.addingTimeInterval(Double(i) * 1.5))
                #expect(!eng.captionsMissing, "seed \(seed) poll \(i)")
            }
            #expect(spy.warnings.isEmpty, "seed \(seed)")
        }
    }

    @Test("Captions turned on late clear the warning")
    func lateCaptionsClear() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            let platform = MeetingPlatform.allCases.randomElement(using: &rng)!
            let silent = Int.random(in: 11...20, using: &rng)
            let queue = Array(repeating: observation(platform, lines: 0), count: silent)
                + [observation(platform, lines: 1), observation(platform, lines: 2)]
            let spy = WarningSpy()
            let eng = engine(queue, spy: spy)
            for i in 0..<queue.count { eng.tick(now: Self.t0.addingTimeInterval(Double(i) * 1.5)) }
            #expect(!eng.captionsMissing, "seed \(seed)")
            #expect(spy.warnings.count == 1, "seed \(seed)")
        }
    }

    @Test("Each new meeting can warn again; the end clears the state")
    func perSession() {
        let spy = WarningSpy()
        let silent = Array(repeating: Optional(observation(.slack, lines: 0)), count: 12)
        // A silent Slack huddle, a gap past the grace window, then a silent Zoom call.
        let zoom = Array(repeating: Optional(MeetingObservation(platform: .zoom, meetingId: "", rawTitle: "Sync", captions: [])), count: 12)
        let eng = engine(silent + [nil, nil] + zoom, spy: spy)
        var t = Self.t0
        for _ in 0..<12 { eng.tick(now: t); t += 1.5 }
        #expect(eng.captionsMissing)
        eng.tick(now: t); t += 30        // gone
        eng.tick(now: t); t += 1.5       // past grace: ended
        #expect(!eng.captionsMissing)
        for _ in 0..<12 { eng.tick(now: t); t += 1.5 }
        #expect(spy.warnings.map(\.platform) == ["Slack", "Zoom"])
    }
}

@MainActor
@Suite("No-captions status")
struct NoCaptionsStatusTests {
    @Test("The capsule says captions are off while a live meeting has none")
    func capsule() {
        let session = CaptureSession(platform: .slack, meetingId: "", title: "Huddle: Saba", startedAt: .now)
        let state = CapturePillState.derive(phase: .capturing, isPolling: true, session: session, captionsMissing: true)
        #expect(state == .noCaptions(title: "Huddle: Saba", platform: "Slack"))
        #expect(state.label == "No captions")
        #expect(state.helpText.contains("Turn on captions in Slack"))
        let normal = CapturePillState.derive(phase: .capturing, isPolling: true, session: session, captionsMissing: false)
        if case .recording = normal {} else { Issue.record("expected recording, got \(normal)") }
    }
}
