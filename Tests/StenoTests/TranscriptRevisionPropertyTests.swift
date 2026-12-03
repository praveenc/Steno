import Foundation
import Testing
@testable import StenoCore

// Meeting apps revise a growing caption's earlier words as recognition settles,
// not just extend it: on 2026-12-02 Slack showed "...Woman hits yes, there we
// go, we hit" and four seconds later "...Woman hit 3 yes, there we go. We hit
// 3. Did we start at 3?". The accumulator kept both. In the saved transcripts
// (2026-07 to 2026-12) 12,435 same-speaker line pairs are such revisions, in
// Zoom, WebEx, and Slack alike.

@Suite("Transcript accumulator revisions (properties)")
struct TranscriptRevisionPropertyTests {
    static let seeds: [UInt64] = Array(1...400)
    static let words = ["so", "the", "budget", "we", "ship", "on", "Friday", "and", "then", "review",
                        "capacity", "plan", "for", "Q3", "with", "Bedrock", "team", "it's", "fine", "OK"]
    static let names = ["Praveen Chamarthi", "Saba Nasserzadeh", "Suraj Abraham"]

    /// Recognition noise on already shown words, shaped like the saved
    /// transcripts: of 12,631 same-speaker revision pairs, 9,009 differ only in
    /// punctuation or case, and the rest mostly change one word near the end.
    /// So: punctuation or case on any later word, and the last shown word
    /// replaced. (Heavier rewrites stay two lines; see the design.)
    static func revise(_ w: [String], _ rng: inout SplitMix64) -> [String] {
        var out = w
        for i in out.indices.dropFirst() where Int.random(in: 0..<4, using: &rng) == 0 {
            out[i] = Bool.random(using: &rng) ? out[i] + (Bool.random(using: &rng) ? "," : ".") : out[i].capitalized
        }
        // The last shown word may still be mid-recognition and change.
        if out.count >= 4, Bool.random(using: &rng) {
            out[out.count - 1] = words.randomElement(using: &rng)!
        }
        return out
    }

    @Test("A caption that grows with revisions accumulates to one line per utterance")
    func revisedGrowth() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            var acc = TranscriptAccumulator()
            var expected: [CapturedLine] = []
            var speaker = Self.names.randomElement(using: &rng)!
            for _ in 0..<Int.random(in: 1...4, using: &rng) {
                speaker = Self.names.filter { $0 != speaker }.randomElement(using: &rng)!
                let final = (0..<Int.random(in: 6...20, using: &rng)).map { _ in Self.words.randomElement(using: &rng)! }
                var shown = Int.random(in: 3...5, using: &rng)
                var last = ""
                while true {
                    // Every read before the last may revise the words already shown.
                    let done = shown >= final.count
                    let read = done ? final : Self.revise(Array(final[..<shown]), &rng)
                    last = read.joined(separator: " ")
                    // Earlier finished lines stay visible above the live one.
                    acc.ingest(visible: Array(expected.suffix(2)) + [CapturedLine(speaker: speaker, text: last)])
                    if done { break }
                    shown = min(final.count, shown + Int.random(in: 1...4, using: &rng))
                }
                expected.append(CapturedLine(speaker: speaker, text: last))
            }
            #expect(acc.lines.map { CapturedLine(speaker: $0.speaker, text: $0.text) } == expected, "seed \(seed)")
        }
    }

    @Test("Distinct utterances that share an opening are kept apart")
    func distinctOpenings() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            var acc = TranscriptAccumulator()
            let who = Self.names.randomElement(using: &rng)!
            // Same three-word opening, then at least four words of different
            // content. (A line of four or fewer words that opens like the next
            // one can merge; see the design.)
            let opening = ["Yeah", "I", "think"]
            let other = ["deploy", "Monday", "costs", "region", "quota", "limits", "approval", "ticket"]
            let a = opening + (0..<Int.random(in: 4...10, using: &rng)).map { _ in Self.words.randomElement(using: &rng)! }
            let b = opening + (0..<Int.random(in: 4...12, using: &rng)).map { _ in other.randomElement(using: &rng)! }
            acc.ingest(visible: [CapturedLine(speaker: who, text: a.joined(separator: " "))])
            acc.ingest(visible: [CapturedLine(speaker: who, text: b.joined(separator: " "))])
            #expect(acc.lines.count == 2, "seed \(seed)")
        }
    }

    @Test("A late, revised re-read of a line already held in full adds nothing")
    func lateRevisedReread() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            var acc = TranscriptAccumulator()
            let who = Self.names.randomElement(using: &rng)!
            let full = (0..<Int.random(in: 8...16, using: &rng)).map { _ in Self.words.randomElement(using: &rng)! }
            acc.ingest(visible: [CapturedLine(speaker: who, text: full.joined(separator: " "))])
            // A stale, shorter read with recognition noise arrives after the
            // full line (WebEx's window swap re-shows older captions).
            let partial = Self.revise(Array(full.prefix(Int.random(in: 4...7, using: &rng))), &rng)
            acc.ingest(visible: [CapturedLine(speaker: who, text: partial.joined(separator: " "))])
            #expect(acc.lines.map(\.text) == [full.joined(separator: " ")], "seed \(seed)")
        }
    }

    @Test("Lines that differ in their first word are different utterances")
    func differentFirstWord() {
        for seed in Self.seeds {
            var rng = SplitMix64(seed: seed)
            var acc = TranscriptAccumulator()
            let who = Self.names.randomElement(using: &rng)!
            // "so we ship Friday" then "and so we ship Friday and review".
            let tail = (0..<Int.random(in: 3...8, using: &rng)).map { _ in Self.words.randomElement(using: &rng)! }
            let first = "Honestly"
            let a = tail.joined(separator: " ")
            let b = ([first] + tail + ["again"]).joined(separator: " ")
            acc.ingest(visible: [CapturedLine(speaker: who, text: a)])
            acc.ingest(visible: [CapturedLine(speaker: who, text: b)])
            #expect(acc.lines.map(\.text) == [a, b], "seed \(seed)")
        }
    }

    @Test("The 2026-12-02 Slack huddle reads back as three lines")
    func liveHuddle() {
        let me = "Praveen Chamarthi"
        // Each poll's visible lines, from the 07:17:40Z to 07:18:09Z dumps.
        let polls: [[String]] = [
            ["So I'm gonna"],
            ["So I'm gonna", "Toggle the caption spanel. So that that test is all"],
            ["So I'm gonna", "Toggle the caption spanel. So that that test is also covered by the This huddle, right"],
            ["So I'm gonna", "Toggle the caption spanel. So that that test is also covered by the This huddle, right?"],
            ["So I'm gonna", "Toggle the caption spanel. So that that test is also covered by the This huddle, right?", "OK. I think we're close to"],
            ["So I'm gonna", "Toggle the caption spanel. So that that test is also covered by the This huddle, right?", "OK. I think we're close to 1.5 minutes. Maybe 3."],
            ["So I'm gonna", "Toggle the caption spanel. So that that test is also covered by the This huddle, right?", "OK. I think we're close to 1.5 minutes. Maybe 3. Getting very close now. Woman hits yes, there we go, we hit"],
            ["So I'm gonna", "Toggle the caption spanel. So that that test is also covered by the This huddle, right?", "OK. I think we're close to 1.5 minutes. Maybe 3. Getting very close now. Woman hit 3 yes, there we go. We hit 3. Did we start at 3? Or do I have to stay for another"],
        ]
        var acc = TranscriptAccumulator()
        for poll in polls { acc.ingest(visible: poll.map { CapturedLine(speaker: me, text: $0) }) }
        #expect(acc.lines.map(\.text) == [
            "So I'm gonna",
            "Toggle the caption spanel. So that that test is also covered by the This huddle, right?",
            "OK. I think we're close to 1.5 minutes. Maybe 3. Getting very close now. Woman hit 3 yes, there we go. We hit 3. Did we start at 3? Or do I have to stay for another",
        ])
    }
}
