import Foundation
import Testing
@testable import StenoCore

// 2026-12-04: ~/.steno/logs/summarization.jsonl was appended forever and never
// rotated, so it grew without bound. It now rotates at 1 MB: the full file
// becomes summarization.1.jsonl (replacing an older one) and a new file starts.

@Suite("Summarization log rotation (properties)")
struct SummarizationLogRotationPropertyTests {
    static let cap = 1_048_576

    static func entry(_ i: Int, detailBytes: Int) -> SummarizationLogEntry {
        SummarizationLogEntry(
            timestamp: Date(timeIntervalSince1970: TimeInterval(1_000_000 + i)),
            transcript: "Zoom_m\(i)_2026-07-18_10-00-00.txt",
            provider: "kiroCLI",
            model: "auto",
            outcome: "failed",
            detail: String(repeating: "x", count: detailBytes),
            noteFile: nil,
            durationMs: i
        )
    }

    static func lines(_ url: URL) -> [String] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n", omittingEmptySubsequences: false).dropLast().map(String.init)
    }

    @Test("The live log stays under the cap plus one line, with one old copy and no lost or split line")
    func rotatesAtCap() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        for seed: UInt64 in 1...8 {
            var rng = SplitMix64(seed: seed)
            let dir = summTempDir()
            defer { try? FileManager.default.removeItem(at: dir) }
            let live = dir.appendingPathComponent(SummarizationLog.fileName)
            let old = dir.appendingPathComponent("summarization.1.jsonl")

            // The expected files, as one generation of lines each.
            var expectedLive: [String] = []
            var expectedOld: [String] = []
            var liveBytes = 0
            var rotations = 0
            for i in 0..<Int.random(in: 20...60, using: &rng) {
                // Mostly small lines, some large, so the cap is crossed by both.
                let detail = Bool.random(using: &rng)
                    ? Int.random(in: 0...2_000, using: &rng)
                    : Int.random(in: 20_000...300_000, using: &rng)
                let e = Self.entry(i, detailBytes: detail)
                let line = String(decoding: try encoder.encode(e), as: UTF8.self)
                if liveBytes >= Self.cap {
                    expectedOld = expectedLive
                    expectedLive = []
                    liveBytes = 0
                    rotations += 1
                }
                expectedLive.append(line)
                liveBytes += line.utf8.count + 1

                SummarizationLog.record(e, directory: dir)

                let size = (try FileManager.default.attributesOfItem(atPath: live.path)[.size] as? Int) ?? 0
                #expect(size < Self.cap + line.utf8.count + 1, "seed \(seed) entry \(i) size \(size)")
            }
            #expect(Self.lines(live) == expectedLive, "seed \(seed) live lines \(Self.lines(live).count) want \(expectedLive.count)")
            #expect(Self.lines(old) == expectedOld, "seed \(seed) old lines \(Self.lines(old).count) want \(expectedOld.count)")
            let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
            let want = rotations > 0 ? ["summarization.1.jsonl", SummarizationLog.fileName] : [SummarizationLog.fileName]
            #expect(files == want, "seed \(seed) rotations \(rotations) files \(files)")
        }
    }
}
