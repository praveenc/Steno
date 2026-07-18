import Foundation

/// Resolves where transcript files live and creates per-session writers.
struct TranscriptStore {
    let directory: URL

    init(directory: URL) { self.directory = directory }

    /// Default location: ~/Library/Application Support/Steno/transcripts
    static func defaultDirectory(fileManager: FileManager = .default) throws -> URL {
        let base = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return base
            .appendingPathComponent("Steno", isDirectory: true)
            .appendingPathComponent("transcripts", isDirectory: true)
    }

    /// Create (if needed) the capture directory and open a writer for a session.
    func makeWriter(
        for session: CaptureSession,
        calendar: Calendar = .current,
        fileManager: FileManager = .default
    ) throws -> TranscriptWriter {
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(session.fileName(calendar: calendar))
        return try TranscriptWriter(url: url)
    }
}

/// Writes a single session's transcript file.
///
/// Two modes: `append` adds lines to the end, and `rewrite` replaces the whole
/// file from the deduplicated transcript state. The capture engine uses
/// `rewrite` because progressive-build collapse can replace a line in place, so
/// the file must always mirror the current deduplicated state rather than being
/// an append-only log.
final class TranscriptWriter {
    let url: URL
    private let handle: FileHandle

    init(url: URL) throws {
        self.url = url
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
        handle = try FileHandle(forWritingTo: url)
        try handle.seekToEnd()
    }

    func append(_ lines: [String]) throws {
        guard !lines.isEmpty else { return }
        let text = lines.joined(separator: "\n") + "\n"
        if let data = text.data(using: .utf8) {
            try handle.write(contentsOf: data)
        }
    }

    /// Replace the entire file with `text` (a trailing newline is added when
    /// non-empty). Truncates any leftover from a previously longer transcript.
    func rewrite(_ text: String) throws {
        let payload = text.isEmpty ? Data() : Data((text + "\n").utf8)
        try handle.seek(toOffset: 0)
        try handle.write(contentsOf: payload)
        try handle.truncate(atOffset: UInt64(payload.count))
    }

    func close() {
        try? handle.close()
    }
}
