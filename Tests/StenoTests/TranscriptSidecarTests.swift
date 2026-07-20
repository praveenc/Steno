import Foundation
import Testing
@testable import StenoCore

@Suite("Transcript sidecar and title preference")
struct TranscriptSidecarTests {

    private func tempDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("steno-sidecar-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("isReal is false for empty and the fallback, true for a real title")
    func isReal() {
        #expect(TitleHygiene.isReal("Fruitstand - Weekly All Team Call"))
        #expect(!TitleHygiene.isReal(""))
        #expect(!TitleHygiene.isReal("   "))
        #expect(!TitleHygiene.isReal(TitleHygiene.fallback))
    }

    @Test("the sidecar path replaces .txt with .meta.json in the same directory")
    func sidecarURL() {
        let transcript = URL(fileURLWithPath: "/x/Zoom_unknown_2026-07-18_10-00-00.txt")
        let sidecar = TranscriptSidecar.url(forTranscript: transcript)
        #expect(sidecar.lastPathComponent == "Zoom_unknown_2026-07-18_10-00-00.meta.json")
        #expect(sidecar.deletingLastPathComponent().path == "/x")
    }

    @Test("a written sidecar round-trips back to an equal value")
    func roundTrip() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = dir.appendingPathComponent("Zoom_unknown_2026-07-18_10-00-00.txt")
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let sidecar = TranscriptSidecar(
            title: "Fruitstand - Weekly All Team Call", platform: "Zoom", startedAt: start
        )
        try sidecar.write(forTranscript: transcript)
        let loaded = try #require(TranscriptSidecar.load(forTranscript: transcript))
        #expect(loaded == sidecar)
    }

    @Test("load returns nil when the sidecar is absent")
    func loadMissing() {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = dir.appendingPathComponent("Zoom_unknown_2026-07-18_10-00-00.txt")
        #expect(TranscriptSidecar.load(forTranscript: transcript) == nil)
    }

    @Test("fromTranscript prefers the sidecar real title over the file id")
    func contextPrefersSidecar() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = dir.appendingPathComponent("Zoom_unknown_2026-07-18_10-00-00.txt")
        try Data("Alice: hi.".utf8).write(to: transcript)
        try TranscriptSidecar(
            title: "Fruitstand - Weekly All Team Call", platform: "Zoom", startedAt: Date()
        ).write(forTranscript: transcript)
        #expect(MeetingContext.fromTranscript(transcript).title == "Fruitstand - Weekly All Team Call")
    }

    @Test("fromTranscript falls back to Untitled meeting without a sidecar")
    func contextFallsBackWithoutSidecar() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = dir.appendingPathComponent("Zoom_unknown_2026-07-18_10-00-00.txt")
        try Data("Alice: hi.".utf8).write(to: transcript)
        #expect(MeetingContext.fromTranscript(transcript).title == "Untitled meeting")
    }

    @Test("fromTranscript ignores a sidecar whose title is only the fallback")
    func contextIgnoresFallbackSidecar() throws {
        let dir = tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let transcript = dir.appendingPathComponent("Zoom_unknown_2026-07-18_10-00-00.txt")
        try Data("Alice: hi.".utf8).write(to: transcript)
        try TranscriptSidecar(
            title: TitleHygiene.fallback, platform: "Zoom", startedAt: Date()
        ).write(forTranscript: transcript)
        #expect(MeetingContext.fromTranscript(transcript).title == "Untitled meeting")
    }
}
