import Foundation
import Testing
@testable import StenoCore

// 2026-12-04 audit: the WebEx OCR kept one process-wide speaker-name map and
// last result, so meeting A's spellings and a result up to 5 s old reached
// meeting B. Its capture gate equalled the 1.5 s poll period, so a poll
// that ran a little early skipped its capture (one capture per 3 s). These
// drive `WebexCaptionOCR.Reads` with a fake clock and fake OCR results.

@Suite("WebEx OCR state per meeting")
struct WebexOCRStatePropertyTests {
    static let seeds: [UInt64] = Array(1...200)
    static let people = ["Ben Schiborr(He", "Mohamed Omar (A", "Justin Thomas", "Amit Arora (AWS)", "cksri(AWS)", "SJC25-03.402"]

    /// A misread of `name` that `SpeakerNames` maps back to `name`: a space
    /// before the parenthesis, or the first one or two letters cut off.
    static func misread(_ name: String, _ rng: inout SplitMix64) -> String {
        switch Int.random(in: 0...2, using: &rng) {
        case 0: name.replacingOccurrences(of: "(", with: " (")
        case 1: String(name.dropFirst())
        default: String(name.dropFirst(2))
        }
    }

    /// Poll every 1.5 s from `start` for `polls` polls; each capture finishes
    /// with `ocr()` before the next poll. Returns every line a poll returned.
    static func run(_ reads: inout WebexCaptionOCR.Reads, from start: Date, polls: Int,
                    ocr: () -> [CapturedLine]) -> [CapturedLine] {
        var out: [CapturedLine] = []
        for k in 0..<polls {
            let now = start.addingTimeInterval(Double(k) * 1.5)
            let (lines, began) = reads.poll(now: now)
            out += lines
            if let began { reads.finish(ocr(), startedAt: began, now: now.addingTimeInterval(0.5)) }
        }
        return out
    }

    // 2026-12-04 bug: speaker spellings carried over from one meeting to the next.
    @Test("No speaker spelling from meeting A appears in meeting B")
    func namesDoNotCarryOver() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            var reads = WebexCaptionOCR.Reads()
            let base = Date(timeIntervalSinceReferenceDate: 1_000_000)
            let aNames = Set(Self.people.shuffled(using: &rng).prefix(Int.random(in: 1...4, using: &rng)))
            reads.reset(meetingStart: base)
            let aPolls = Int.random(in: 1...8, using: &rng)
            _ = Self.run(&reads, from: base, polls: aPolls) {
                aNames.map { CapturedLine(speaker: $0, text: "in meeting A") }
            }
            // Meeting B starts within the 5 s freshness window of A's last
            // result; its people are read with spellings A's map would fold
            // into A's.
            let bStart = base.addingTimeInterval(Double(aPolls) * 1.5 + Double(Int.random(in: 0...6, using: &rng)) * 0.5)
            let bRaw = aNames.map { Self.misread($0, &rng) }
            reads.reset(meetingStart: bStart)
            let out = Self.run(&reads, from: bStart, polls: Int.random(in: 1...8, using: &rng)) {
                bRaw.map { CapturedLine(speaker: $0, text: "in meeting B") }
            }
            let leaked = out.filter { aNames.subtracting(bRaw).contains($0.speaker) || $0.text == "in meeting A" }
            #expect(leaked.isEmpty, "seed \(seed): \(leaked.map(\.speaker))")
        }
    }

    // 2026-12-04 bug: a capture started in meeting A landed in meeting B.
    @Test("A result from a capture started before the meeting is dropped")
    func staleResultDropped() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            var reads = WebexCaptionOCR.Reads()
            let base = Date(timeIntervalSinceReferenceDate: 2_000_000)
            reads.reset(meetingStart: base)
            // A's capture is still running when B starts and finishes after.
            guard let began = reads.poll(now: base).start else { Issue.record("seed \(seed): no capture"); continue }
            let bStart = base.addingTimeInterval(Double(Int.random(in: 1...8, using: &rng)) * 0.25)
            reads.reset(meetingStart: bStart)
            let done = bStart.addingTimeInterval(Double(Int.random(in: 0...12, using: &rng)) * 0.25)
            reads.finish([CapturedLine(speaker: "Justin Thomas", text: "said in A")], startedAt: began, now: done)
            // Every poll within the freshness window after it finished.
            let out = (0..<Int.random(in: 1...4, using: &rng)).flatMap { k in
                reads.poll(now: done.addingTimeInterval(Double(k) * 1.5)).lines
            }
            #expect(!out.contains { $0.text == "said in A" }, "seed \(seed)")
        }
    }

    // 2026-12-04 bug: with the gate equal to the poll period, an early poll skipped its capture.
    @Test("Polls jittered 0.2 s around 1.5 s each start a capture, never overlapping")
    func gateToleratesJitter() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            var reads = WebexCaptionOCR.Reads()
            var now = Date(timeIntervalSinceReferenceDate: 3_000_000)
            var starts: [Date] = []
            for _ in 0..<40 {
                if let began = reads.poll(now: now).start {
                    starts.append(began)
                    // A second poll while this capture runs must not start another.
                    #expect(reads.poll(now: now.addingTimeInterval(0.1)).start == nil, "seed \(seed)")
                    reads.finish([], startedAt: began, now: now.addingTimeInterval(Double.random(in: 0.2...1.0, using: &rng)))
                }
                now = now.addingTimeInterval(1.5 + Double.random(in: -0.2...0.2, using: &rng))
            }
            #expect(starts.count == 40, "seed \(seed): \(starts.count) captures in 40 polls")
            // The rate stays bounded: captures are at least the gate apart.
            let gaps = zip(starts.dropFirst(), starts).map { $0.timeIntervalSince($1) }
            #expect(gaps.allSatisfy { $0 >= WebexCaptionOCR.minPollInterval - WebexCaptionOCR.pollJitterTolerance }, "seed \(seed): \(gaps.min() ?? 0)")
        }
    }
}

/// Records each meeting-state reset the engine asks of its source.
final class ResetSpySource: MeetingSource {
    private var queue: [MeetingObservation?]
    private(set) var resets: [Date] = []
    init(_ queue: [MeetingObservation?]) { self.queue = queue }
    func currentObservation() -> MeetingObservation? { queue.isEmpty ? nil : queue.removeFirst() }
    func resetMeetingState(startedAt: Date) { resets.append(startedAt) }
}

@MainActor
@Suite("Capture engine per-meeting source state")
struct CaptureEngineMeetingResetTests {
    // 2026-12-04 bug: the WebEx source was never told a meeting began, and a
    // line it read during the previous meeting landed in the new one.
    @Test("Each session start resets the source, and lines read before it are dropped")
    func resetsAndDropsEarlierLines() throws {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("StenoTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        for seed in WebexOCRStatePropertyTests.seeds.prefix(40) {
            var rng = SplitMix64(seed: seed)
            let base = Date(timeIntervalSinceReferenceDate: 4_000_000 + Double(seed) * 10_000)
            let meetings = Int.random(in: 1...4, using: &rng)
            var queue: [MeetingObservation?] = []
            var starts: [Date] = []
            var tick = 0
            for m in 0..<meetings {
                let polls = Int.random(in: 1...4, using: &rng)
                starts.append(base.addingTimeInterval(Double(tick) * 1.5))
                for p in 0..<polls {
                    let now = base.addingTimeInterval(Double(tick) * 1.5)
                    // The first poll of every later meeting still shows the
                    // previous meeting's line, stamped when it was read.
                    var lines = [CapturedLine(speaker: "P\(m)", text: "meeting \(m) line \(p)", timestamp: now)]
                    if p == 0, m > 0 { lines.insert(CapturedLine(speaker: "P\(m - 1)", text: "late from \(m - 1)", timestamp: now.addingTimeInterval(-1)), at: 0) }
                    queue.append(MeetingObservation(platform: .webex, meetingId: "w-\(m)", rawTitle: "Meeting \(m)", captions: lines))
                    tick += 1
                }
            }
            let source = ResetSpySource(queue)
            let eng = CaptureEngine(source: source, store: TranscriptStore(directory: dir), authorizer: AlwaysTrustedAuthorizer())
            var saved: [URL] = []
            eng.onTranscriptSaved = { saved.append($0.url) }
            for k in 0...tick { eng.tick(now: base.addingTimeInterval(Double(k) * 1.5)) }
            eng.finishCurrentSession()
            #expect(source.resets == starts, "seed \(seed)")
            for url in saved {
                let text = try String(contentsOf: url, encoding: .utf8)
                #expect(!text.contains("late from"), "seed \(seed): \(text)")
            }
        }
    }
}
