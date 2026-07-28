import Foundation

/// Resolves where transcript files live and creates per-session writers.
struct TranscriptStore {
    let directory: URL

    init(directory: URL) { self.directory = directory }

    /// Default location: ~/.steno/transcripts
    static func defaultDirectory(fileManager: FileManager = .default) throws -> URL {
        StenoPaths.baseDirectory(fileManager: fileManager)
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

    /// Remove a transcript file only when it is empty (zero bytes). Used to clean
    /// up the placeholder a writer creates up front when a session ends without
    /// capturing any caption text. A non-empty file is never touched.
    func removeIfEmpty(_ url: URL, fileManager: FileManager = .default) throws {
        let size = (try? fileManager.attributesOfItem(atPath: url.path)[.size] as? Int) ?? nil
        guard size == 0 else { return }
        try fileManager.removeItem(at: url)
    }
}

/// Writes a single session's transcript file.
///
/// Two modes: `append` adds lines to the end, and `rewrite` replaces the whole
/// file from the deduplicated transcript state. The capture engine uses
/// `rewrite` because progressive-build collapse can replace a line in place, so
/// the file must always mirror the current deduplicated state rather than being
/// an append-only log.
///
/// `rewrite` is atomic: it writes the payload to a sibling temporary file and
/// renames it into place, so the transcript path always resolves to a complete
/// file (the previous full state or the new full state) and an interrupted write
/// never leaves a torn transcript. Because an atomic replace swaps the file's
/// inode, the writer holds no persistent handle across rewrites; each write opens
/// what it needs and completes on its own.
final class TranscriptWriter {
    let url: URL

    init(url: URL) throws {
        self.url = url
        // Create the file up front so the one-file-per-session contract and the
        // reveal-in-Finder affordance hold immediately, even before the first
        // caption is written.
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
    }

    func append(_ lines: [String]) throws {
        guard !lines.isEmpty else { return }
        let text = lines.joined(separator: "\n") + "\n"
        guard let data = text.data(using: .utf8) else { return }
        // Open, seek to end, write, and close within the call rather than holding
        // a shared handle, so append never races the atomic inode swap `rewrite`
        // performs.
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: data)
    }

    /// Replace the entire file with `text` (a trailing newline is added when
    /// non-empty). The write is atomic: the payload is written to a temporary
    /// file and renamed onto `url`, so a reader sees either the whole previous
    /// transcript or the whole new one, and a shorter payload leaves no stale
    /// remainder from a previously longer transcript.
    func rewrite(_ text: String) throws {
        let payload = text.isEmpty ? Data() : Data((text + "\n").utf8)
        try payload.write(to: url, options: .atomic)
    }

    /// No persistent handle is held, so there is nothing to close. Kept so
    /// callers that finalize a session need no change.
    func close() {}
}
