import Foundation

/// Filename and YAML-frontmatter helpers for Obsidian-style note files.
///
/// A note is `YYYY-MM-DD <Title>.md` with a small YAML frontmatter block that
/// records the meeting `title`, `date`, `platform`, the transcript it came from
/// (`source`, the stable lookup key), and the `people` who took part. The body
/// below the frontmatter is the deterministic Markdown from
/// `SummaryMarkdownRenderer`, so its H1 title still leads the body.
enum NoteFile {
    // MARK: - Filenames

    /// The base filename (without extension) for a note: a sortable date prefix
    /// then a filesystem-safe title, for example "2026-07-18 Weekly sync".
    static func baseName(date: Date, title: String, timeZone: TimeZone = .current) -> String {
        "\(dateStamp(date, timeZone: timeZone)) \(sanitize(title))"
    }

    /// A `yyyy-MM-dd` stamp in the given time zone.
    static func dateStamp(_ date: Date, timeZone: TimeZone = .current) -> String {
        stamp(date, format: "yyyy-MM-dd", timeZone: timeZone)
    }

    /// An `HHmm` stamp in the given time zone, used to disambiguate two meetings
    /// that share a day and a title.
    static func timeStamp(_ date: Date, timeZone: TimeZone = .current) -> String {
        stamp(date, format: "HHmm", timeZone: timeZone)
    }

    private static func stamp(_ date: Date, format: String, timeZone: TimeZone) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        f.dateFormat = format
        return f.string(from: date)
    }

    /// Make a title safe for a filename on macOS, Windows, and inside an Obsidian
    /// vault: drop path separators and other reserved characters, collapse
    /// whitespace, trim, cap the length, and fall back when nothing usable is
    /// left.
    static func sanitize(_ title: String) -> String {
        let reserved = CharacterSet(charactersIn: "/\\:*?\"<>|")
        let mapped = String(String.UnicodeScalarView(
            title.unicodeScalars.map { reserved.contains($0) ? " " : $0 }
        ))
        let collapsed = mapped
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        let trimmed = collapsed.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        let capped = String(trimmed.prefix(120)).trimmingCharacters(in: .whitespaces)
        return capped.isEmpty ? TitleHygiene.fallback : capped
    }

    // MARK: - Rendering

    /// Render one note: a YAML frontmatter block followed by the rendered summary
    /// body. `people` is omitted entirely when there are no participants.
    static func render(
        summary: MeetingSummary,
        date: Date,
        platform: String,
        source: String,
        timeZone: TimeZone = .current
    ) -> String {
        var lines: [String] = ["---"]
        lines.append("title: \(quoted(summary.title))")
        lines.append("date: \(dateStamp(date, timeZone: timeZone))")
        lines.append("platform: \(quoted(platform))")
        lines.append("source: \(quoted(source))")
        let people = summary.participants.filter {
            !$0.trimmingCharacters(in: .whitespaces).isEmpty
        }
        if !people.isEmpty {
            lines.append("people:")
            for person in people { lines.append("  - \(quoted(person))") }
        }
        lines.append("---")
        lines.append("")
        return lines.joined(separator: "\n") + "\n" + SummaryMarkdownRenderer.render(summary)
    }

    /// Double-quote a scalar for YAML, escaping backslashes and quotes.
    static func quoted(_ s: String) -> String {
        let escaped = s
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    // MARK: - Parsing

    /// The transcript filename recorded in a note's frontmatter `source:` field,
    /// or nil when the text has no frontmatter or no source. This is how the
    /// browser and pipeline find the note for a given transcript.
    static func source(fromMarkdown text: String) -> String? {
        scalars(fromMarkdown: text)?["source"]
    }

    /// The display title for a note: its frontmatter `title:` when present and not
    /// a generic placeholder, else the first H1 heading. Returns nil when neither
    /// yields a usable title, so the caller keeps the file-derived id.
    static func title(fromMarkdown text: String) -> String? {
        if let raw = scalars(fromMarkdown: text)?["title"], !raw.isEmpty {
            return usableTitle(raw)
        }
        // No usable frontmatter title: fall back to the first body H1, scanning
        // past any frontmatter block (so the opening "---" does not end the scan)
        // and tolerating a heading a model wrapped in a blockquote.
        for rawLine in bodyAfterFrontmatter(text).split(separator: "\n", omittingEmptySubsequences: false) {
            let line = TitleHygiene.stripBlockquoteMarker(
                String(rawLine).trimmingCharacters(in: .whitespaces)
            )
            if line.isEmpty { continue }
            guard line.hasPrefix("# ") else { return nil }
            return usableTitle(String(line.dropFirst(2)))
        }
        return nil
    }

    /// The note text with any leading YAML frontmatter block removed, so a body
    /// H1 rescan is not blocked by the opening "---". Text without a leading
    /// frontmatter block is returned unchanged.
    private static func bodyAfterFrontmatter(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        var start = 0
        while start < lines.count,
              lines[start].trimmingCharacters(in: .whitespaces).isEmpty {
            start += 1
        }
        guard start < lines.count,
              lines[start].trimmingCharacters(in: .whitespaces) == "---" else {
            return text
        }
        var end = start + 1
        while end < lines.count,
              lines[end].trimmingCharacters(in: .whitespaces) != "---" {
            end += 1
        }
        if end < lines.count { end += 1 }
        return lines[end...].joined(separator: "\n")
    }

    private static func usableTitle(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let cleaned = TitleHygiene.clean(trimmed)
        return cleaned == TitleHygiene.fallback ? nil : cleaned
    }

    /// Parse the leading YAML frontmatter block into top-level scalar key/value
    /// pairs. Indented list items (the `people` entries) are ignored. Returns nil
    /// when the text does not open with a frontmatter block.
    static func scalars(fromMarkdown text: String) -> [String: String]? {
        var lines = text.components(separatedBy: "\n")
        while let first = lines.first, first.trimmingCharacters(in: .whitespaces).isEmpty {
            lines.removeFirst()
        }
        guard lines.first?.trimmingCharacters(in: .whitespaces) == "---" else { return nil }
        lines.removeFirst()
        var out: [String: String] = [:]
        for line in lines {
            if line.trimmingCharacters(in: .whitespaces) == "---" { break }
            // Only top-level keys: a non-whitespace first character.
            guard let first = line.unicodeScalars.first,
                  !CharacterSet.whitespaces.contains(first) else { continue }
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = String(line[..<colon]).trimmingCharacters(in: .whitespaces)
            let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty, !value.isEmpty else { continue }
            out[key] = unquote(value)
        }
        return out
    }

    /// Strip surrounding double quotes and unescape, mirroring `quoted`.
    static func unquote(_ v: String) -> String {
        guard v.count >= 2, v.hasPrefix("\""), v.hasSuffix("\"") else { return v }
        let inner = String(v.dropFirst().dropLast())
        return inner
            .replacingOccurrences(of: "\\\"", with: "\"")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }
}
