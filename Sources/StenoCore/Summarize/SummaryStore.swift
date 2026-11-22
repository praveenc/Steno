import Foundation

/// Resolves where note files live, writes one note per transcript, and finds the
/// note that belongs to a transcript.
///
/// Notes are Obsidian-friendly: `YYYY-MM-DD <Title>.md` with YAML frontmatter
/// that records the meeting `title`, `date`, `platform`, the transcript it came
/// from (`source`, the stable lookup key), and the `people` who took part. The
/// friendly name is not derivable from a transcript, so the note for a transcript
/// is found by scanning the directory for the note whose frontmatter `source`
/// matches the transcript filename.
struct SummaryStore: Sendable {
    let directory: URL

    init(directory: URL) { self.directory = directory }

    /// Default location: ~/.steno/summaries
    static func defaultDirectory(fileManager: FileManager = .default) throws -> URL {
        StenoPaths.baseDirectory(fileManager: fileManager)
            .appendingPathComponent("summaries", isDirectory: true)
    }

    /// One note the browser can list: its file URL and its display title.
    struct NoteRef: Equatable, Sendable {
        let url: URL
        let title: String?
    }

    /// Map every note in the directory by the transcript filename it records in
    /// frontmatter. Notes without a `source` (a stray file, a hand-edited note)
    /// are skipped. Reading each note once here lets the browser resolve status
    /// and titles in a single pass.
    func index(fileManager: FileManager = .default) -> [String: NoteRef] {
        guard let items = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        ) else { return [:] }
        var out: [String: NoteRef] = [:]
        for url in items where url.pathExtension == "md" {
            guard let text = try? String(contentsOf: url, encoding: .utf8),
                  let source = NoteFile.source(fromMarkdown: text) else { continue }
            out[source] = NoteRef(url: url, title: NoteFile.title(fromMarkdown: text))
        }
        return out
    }

    /// The existing note for a transcript, matched by frontmatter `source`.
    func noteURL(forTranscript transcript: URL, fileManager: FileManager = .default) -> URL? {
        index(fileManager: fileManager)[transcript.lastPathComponent]?.url
    }

    func hasSummary(forTranscript transcript: URL, fileManager: FileManager = .default) -> Bool {
        noteURL(forTranscript: transcript, fileManager: fileManager) != nil
    }

    /// Write the note for a transcript. The filename is `YYYY-MM-DD <Title>.md`;
    /// when a different meeting already holds that name on the same day, an HHmm
    /// suffix disambiguates, and a numeric suffix after that. Re-summarizing
    /// overwrites the transcript's existing note, and when a new title changes
    /// the filename the stale file is removed, so there is always exactly one
    /// note per transcript and a note never overwrites another transcript's.
    @discardableResult
    func write(
        summary: MeetingSummary,
        forTranscript transcript: URL,
        date: Date,
        platform: String,
        timeZone: TimeZone = .current,
        fileManager: FileManager = .default
    ) throws -> URL {
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let source = transcript.lastPathComponent
        let existing = noteURL(forTranscript: transcript, fileManager: fileManager)
        let base = NoteFile.baseName(date: date, title: summary.title, timeZone: timeZone)
        let stamp = NoteFile.timeStamp(date, timeZone: timeZone)
        // Probe candidates until one is free or already belongs to this
        // transcript. Only the base name used to be checked, so a third
        // same-title note in one minute overwrote the second.
        func isUsable(_ url: URL) -> Bool {
            !fileManager.fileExists(atPath: url.path) || sourceOf(url, fileManager: fileManager) == source
        }
        var target = directory.appendingPathComponent("\(base).md")
        if !isUsable(target) {
            target = directory.appendingPathComponent("\(base) \(stamp).md")
            var n = 2
            while !isUsable(target) {
                target = directory.appendingPathComponent("\(base) \(stamp)-\(n).md")
                n += 1
            }
        }
        let content = NoteFile.render(
            summary: summary,
            date: date,
            platform: platform,
            source: source,
            timeZone: timeZone
        )
        try Data(content.utf8).write(to: target, options: .atomic)
        // Remove a stale note only when it is genuinely a different file. Compare
        // resolved paths: `index()` returns symlink-resolved URLs, so a raw URL
        // comparison could treat the note we just wrote as stale and delete it
        // when the notes directory (a chosen vault) sits under a symlink.
        if let existing,
           existing.resolvingSymlinksInPath() != target.resolvingSymlinksInPath() {
            try? fileManager.removeItem(at: existing)
        }
        return target
    }

    private func sourceOf(_ url: URL, fileManager: FileManager) -> String? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return NoteFile.source(fromMarkdown: text)
    }
}
