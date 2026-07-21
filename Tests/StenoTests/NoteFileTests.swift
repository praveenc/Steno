import Foundation
import Testing
@testable import StenoCore

@Suite("Note file format")
struct NoteFileTests {
    private let utc = TimeZone(identifier: "UTC")!

    /// 2026-07-18 14:05 UTC, built from components so the stamp is deterministic.
    private var date: Date {
        var c = DateComponents()
        c.year = 2026; c.month = 7; c.day = 18; c.hour = 14; c.minute = 5
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = utc
        return cal.date(from: c)!
    }

    // MARK: - Filenames

    @Test("baseName is a sortable date prefix then the sanitized title")
    func baseNameFormat() {
        #expect(NoteFile.baseName(date: date, title: "Weekly sync", timeZone: utc) == "2026-07-18 Weekly sync")
    }

    @Test("sanitize strips reserved characters, collapses whitespace, and trims")
    func sanitizeCleans() {
        #expect(NoteFile.sanitize("a/b:c*?\"<>|d") == "a b c d")
        #expect(NoteFile.sanitize("  lots   of   space  ") == "lots of space")
        #expect(NoteFile.sanitize("trailing dots...") == "trailing dots")
    }

    @Test("sanitize falls back when nothing usable remains")
    func sanitizeFallback() {
        #expect(NoteFile.sanitize("   ") == TitleHygiene.fallback)
        #expect(NoteFile.sanitize("///") == TitleHygiene.fallback)
    }

    @Test("sanitize caps the length")
    func sanitizeCaps() {
        #expect(NoteFile.sanitize(String(repeating: "x", count: 300)).count == 120)
    }

    @Test("timeStamp is an HHmm stamp in the given zone")
    func timeStampFormat() {
        #expect(NoteFile.timeStamp(date, timeZone: utc) == "1405")
    }

    // MARK: - Rendering

    @Test("render writes frontmatter with quoted scalars and the summary body")
    func renderFrontmatter() {
        let summary = MeetingSummary(
            title: "Design review",
            overview: "We reviewed the design.",
            participants: ["Alice", "Bob"]
        )
        let text = NoteFile.render(
            summary: summary,
            date: date,
            platform: "Zoom",
            source: "Zoom_m1_2026-07-18_14-05-00.txt",
            timeZone: utc
        )
        #expect(text.hasPrefix("---\n"))
        #expect(text.contains("title: \"Design review\"\n"))
        #expect(text.contains("date: 2026-07-18\n"))
        #expect(text.contains("platform: \"Zoom\"\n"))
        #expect(text.contains("source: \"Zoom_m1_2026-07-18_14-05-00.txt\"\n"))
        #expect(text.contains("people:\n"))
        #expect(text.contains("  - \"Alice\"\n"))
        #expect(text.contains("  - \"Bob\"\n"))
        // The rendered body still leads with the H1 title.
        #expect(text.contains("\n# Design review"))
        #expect(text.contains("We reviewed the design."))
    }

    @Test("render omits the people field when there are no participants")
    func renderOmitsEmptyPeople() {
        let summary = MeetingSummary(title: "Solo", overview: "Just me.")
        let text = NoteFile.render(summary: summary, date: date, platform: "Zoom", source: "s.txt", timeZone: utc)
        #expect(!text.contains("people:"))
    }

    @Test("render skips blank participant names")
    func renderSkipsBlankPeople() {
        let summary = MeetingSummary(title: "T", overview: "o", participants: ["Alice", "  ", ""])
        let text = NoteFile.render(summary: summary, date: date, platform: "Zoom", source: "s.txt", timeZone: utc)
        #expect(text.contains("  - \"Alice\"\n"))
        #expect(!text.contains("  - \"\"\n"))
    }

    @Test("render quotes and escapes a title with quotes and backslashes")
    func renderEscapes() {
        let summary = MeetingSummary(title: "A \"quoted\" \\ title", overview: "x")
        let text = NoteFile.render(summary: summary, date: date, platform: "Zoom", source: "s.txt", timeZone: utc)
        #expect(text.contains("title: \"A \\\"quoted\\\" \\\\ title\"\n"))
    }

    // MARK: - Parsing

    @Test("source reads the frontmatter source and returns nil without frontmatter")
    func sourceExtraction() {
        #expect(NoteFile.source(fromMarkdown: "---\nsource: \"a.txt\"\n---\n\n# Hi\n") == "a.txt")
        #expect(NoteFile.source(fromMarkdown: "# No frontmatter\n") == nil)
    }

    @Test("title prefers a usable frontmatter title, else the first H1")
    func titleExtraction() {
        #expect(NoteFile.title(fromMarkdown: "---\ntitle: \"Real title\"\n---\n\n# Body H1\n") == "Real title")
        #expect(NoteFile.title(fromMarkdown: "# Just an H1\n\ntext\n") == "Just an H1")
    }

    @Test("title returns nil for a generic placeholder title")
    func titleGenericIsNil() {
        #expect(NoteFile.title(fromMarkdown: "---\ntitle: \"Meeting\"\n---\n\n# Meeting\n") == nil)
        #expect(NoteFile.title(fromMarkdown: "# Untitled\n") == nil)
    }

    @Test("title recovers a blockquoted body H1 when the frontmatter title is empty")
    func titleRecoversBlockquotedH1() {
        let md = "---\ntitle: \"\"\ndate: 2026-07-21\n---\n\n> # Bedrock Governance Sync\n\n## Participants\n"
        #expect(NoteFile.title(fromMarkdown: md) == "Bedrock Governance Sync")
    }

    @Test("scalars parses top-level keys and ignores indented list items")
    func scalarsParse() {
        let text = "---\ntitle: \"T\"\nplatform: \"Zoom\"\npeople:\n  - \"Alice\"\n---\n\nbody\n"
        let scalars = NoteFile.scalars(fromMarkdown: text)
        #expect(scalars?["title"] == "T")
        #expect(scalars?["platform"] == "Zoom")
        #expect(scalars?["people"] == nil) // the list header has no scalar value
        #expect(NoteFile.scalars(fromMarkdown: "no frontmatter\n") == nil)
    }

    @Test("unquote strips quotes and unescapes")
    func unquoteWorks() {
        #expect(NoteFile.unquote("\"plain\"") == "plain")
        #expect(NoteFile.unquote("\"a \\\"q\\\" b\"") == "a \"q\" b")
        #expect(NoteFile.unquote("bare") == "bare")
    }

    @Test("a rendered note round-trips back through the parsers")
    func roundTrip() {
        let summary = MeetingSummary(title: "Planning", overview: "o", participants: ["Cara"])
        let text = NoteFile.render(summary: summary, date: date, platform: "WebEx", source: "w.txt", timeZone: utc)
        #expect(NoteFile.source(fromMarkdown: text) == "w.txt")
        #expect(NoteFile.title(fromMarkdown: text) == "Planning")
        #expect(NoteFile.scalars(fromMarkdown: text)?["platform"] == "WebEx")
        #expect(NoteFile.scalars(fromMarkdown: text)?["date"] == "2026-07-18")
    }
}
