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

/// Appends transcript lines to a single session file, in order.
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

    func close() {
        try? handle.close()
    }
}
