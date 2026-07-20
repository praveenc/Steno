import Foundation

/// One recorded summarization attempt, appended as a single JSON line to the
/// summarization log. `transcript` is the transcript file name only (not a full
/// path) and `noteFile` is the written note file name on success, so the log is
/// useful for debugging without carrying full paths or transcript content.
struct SummarizationLogEntry: Codable, Equatable, Sendable {
    let timestamp: Date
    let transcript: String
    let provider: String
    let model: String
    /// One of: done, failed, skipped, notConfigured.
    let outcome: String
    /// A short reason for a failure or skip; nil on success.
    let detail: String?
    /// The written note file name on success; nil otherwise.
    let noteFile: String?
    /// Wall-clock milliseconds for the provider call and note write; nil when the
    /// attempt ended before the provider ran.
    let durationMs: Int?
}

/// Append-only JSON Lines log of summarization attempts.
///
/// One line per attempt is written best-effort at every terminal outcome of the
/// pipeline, so a user can see whether and why any transcript was summarized.
/// Writing is best-effort: any error is swallowed so logging never blocks or
/// breaks summarization or capture. The log lives under Steno's base directory,
/// so it is easy to reach from a terminal.
enum SummarizationLog {
    static let fileName = "summarization.jsonl"

    /// The default logs directory, `~/.steno/logs`, derived from the single base
    /// directory. Not created here; `record` creates it on first write.
    static func defaultDirectory(fileManager: FileManager = .default) -> URL {
        StenoPaths.baseDirectory(fileManager: fileManager)
            .appendingPathComponent("logs", isDirectory: true)
    }

    /// Append one entry as a single JSON line to
    /// `<directory>/summarization.jsonl`. Best-effort: any failure is ignored so
    /// logging never affects summarization or capture.
    static func record(
        _ entry: SummarizationLogEntry,
        directory: URL,
        fileManager: FileManager = .default
    ) {
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent(fileName)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.sortedKeys]
            var line = try encoder.encode(entry)
            line.append(0x0A)
            if fileManager.fileExists(atPath: url.path) {
                let handle = try FileHandle(forWritingTo: url)
                defer { try? handle.close() }
                try handle.seekToEnd()
                try handle.write(contentsOf: line)
            } else {
                try line.write(to: url)
            }
        } catch {
            // Best-effort: logging never blocks or breaks summarization.
        }
    }
}
