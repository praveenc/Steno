import Foundation
import Testing
@testable import StenoCore

@Suite("Summarization log")
struct SummarizationLogTests {
    @Test("record appends one JSON line per entry")
    func appendsJSONL() throws {
        let dir = summTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let e1 = SummarizationLogEntry(
            timestamp: Date(timeIntervalSince1970: 1_000_000),
            transcript: "Zoom_a_2026-07-18_10-00-00.txt",
            provider: "bedrockRuntimeSigV4",
            model: "global.anthropic.claude-sonnet-4-6",
            outcome: "done",
            detail: nil,
            noteFile: "2026-07-18 Weekly sync.md",
            durationMs: 1234
        )
        let e2 = SummarizationLogEntry(
            timestamp: Date(timeIntervalSince1970: 1_000_100),
            transcript: "Zoom_b_2026-07-18_11-00-00.txt",
            provider: "kiroCLI",
            model: "auto",
            outcome: "failed",
            detail: "no model access",
            noteFile: nil,
            durationMs: 42
        )
        SummarizationLog.record(e1, directory: dir)
        SummarizationLog.record(e2, directory: dir)

        let url = dir.appendingPathComponent(SummarizationLog.fileName)
        let text = try String(contentsOf: url, encoding: .utf8)
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        #expect(lines.count == 2)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        #expect(try decoder.decode(SummarizationLogEntry.self, from: Data(lines[0].utf8)) == e1)
        #expect(try decoder.decode(SummarizationLogEntry.self, from: Data(lines[1].utf8)) == e2)
    }

    @Test("defaultDirectory is the logs folder under the base directory")
    func defaultDirectoryIsUnderBase() {
        let dir = SummarizationLog.defaultDirectory()
        #expect(dir.lastPathComponent == "logs")
        #expect(dir.deletingLastPathComponent().lastPathComponent == ".steno")
    }
}
