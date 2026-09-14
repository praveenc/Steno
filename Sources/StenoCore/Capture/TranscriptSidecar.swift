import Foundation

/// A small JSON file written next to a transcript that records the meeting facts
/// known only at capture time, most importantly the real meeting title.
///
/// The transcript file itself holds only caption text, and a later re-summarize
/// rebuilds its context from the file name alone (which carries no title). The
/// sidecar preserves the captured title so both the first summary and any manual
/// re-summarize can prefer the real scheduled title over an AI-generated one. It
/// lives at `<transcript-base-name>.meta.json` beside the `.txt`, inside Steno's
/// own transcripts directory. Reading and writing are best-effort: a missing or
/// unreadable sidecar simply means the file-name-derived context stands, so
/// capture and summarization never depend on it.
struct TranscriptSidecar: Codable, Equatable, Sendable {
    var title: String
    var platform: String
    var startedAt: Date
    /// The meeting's wall-clock length, computed from the caption timestamp span
    /// at finalize. Optional: older sidecars written before this field decode to
    /// nil, and the reader falls back to deriving the duration from the
    /// transcript body. Persisting it here lets the Notes list show a meeting's
    /// length without re-reading the whole transcript on every refresh.
    var duration: TimeInterval?

    init(title: String, platform: String, startedAt: Date, duration: TimeInterval? = nil) {
        self.title = title
        self.platform = platform
        self.startedAt = startedAt
        self.duration = duration
    }

    /// The sidecar path for a transcript: the same base name with a `.meta.json`
    /// extension in place of `.txt`, in the same directory.
    static func url(forTranscript transcript: URL) -> URL {
        let base = transcript.deletingPathExtension().lastPathComponent
        return transcript.deletingLastPathComponent()
            .appendingPathComponent(base + ".meta.json")
    }

    /// Decode the sidecar for a transcript, or nil when it is absent or unreadable.
    static func load(
        forTranscript transcript: URL,
        fileManager: FileManager = .default
    ) -> TranscriptSidecar? {
        let url = url(forTranscript: transcript)
        guard fileManager.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(TranscriptSidecar.self, from: data)
    }

    /// Write the sidecar beside a transcript. Throws only on an encode or write
    /// failure; callers on the capture path invoke this best-effort.
    func write(forTranscript transcript: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        try data.write(to: Self.url(forTranscript: transcript), options: .atomic)
    }
}
