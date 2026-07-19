import Foundation

/// Resolves where summary files live and writes one summary per transcript.
///
/// A summary sits beside no one: it is a simple, findable intermediate artifact
/// named for its transcript (same stem, `.summary.md`). The later notes-vault
/// stage reads these to build the Obsidian note.
struct SummaryStore {
    let directory: URL

    init(directory: URL) { self.directory = directory }

    /// Default location: ~/Library/Application Support/Steno/summaries
    static func defaultDirectory(fileManager: FileManager = .default) throws -> URL {
        let base = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return base
            .appendingPathComponent("Steno", isDirectory: true)
            .appendingPathComponent("summaries", isDirectory: true)
    }

    /// The summary file URL for a transcript: same stem, `.summary.md`.
    func summaryURL(forTranscript transcript: URL) -> URL {
        let stem = transcript.deletingPathExtension().lastPathComponent
        return directory.appendingPathComponent("\(stem).summary.md")
    }

    func hasSummary(forTranscript transcript: URL, fileManager: FileManager = .default) -> Bool {
        fileManager.fileExists(atPath: summaryURL(forTranscript: transcript).path)
    }

    @discardableResult
    func write(
        markdown: String,
        forTranscript transcript: URL,
        fileManager: FileManager = .default
    ) throws -> URL {
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = summaryURL(forTranscript: transcript)
        try Data(markdown.utf8).write(to: url)
        return url
    }
}
