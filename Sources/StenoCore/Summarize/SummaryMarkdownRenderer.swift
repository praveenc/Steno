import Foundation

/// Renders a `MeetingSummary` to Markdown.
///
/// When the summary carries a free-form `body` (the model wrote the note as
/// prose), that body is emitted directly, with its leading H1 forced to match
/// the summary's title so the frontmatter title and the note heading always
/// agree, even when a captured title overrode the model's.
///
/// Otherwise the legacy structured shape is rendered deterministically: the
/// layout is fixed and derived only from the summary's fields, optional sections
/// with no items are omitted, and rendering the same value always produces the
/// same output.
enum SummaryMarkdownRenderer {
    static func render(_ summary: MeetingSummary) -> String {
        if !summary.body.isEmpty {
            return renderBody(summary)
        }

        var out: [String] = []
        out.append("# \(summary.title)")

        if !summary.overview.isEmpty {
            out.append("")
            out.append("## Overview")
            out.append("")
            out.append(summary.overview)
        }

        appendBulletSection(&out, heading: "Participants", items: summary.participants)
        appendBulletSection(&out, heading: "Key Points", items: summary.keyPoints)
        appendBulletSection(&out, heading: "Decisions", items: summary.decisions)
        appendActionItems(&out, items: summary.actionItems)
        appendBulletSection(&out, heading: "Follow-ups", items: summary.followUps)
        if let topics = summary.topics {
            appendBulletSection(&out, heading: "Topics", items: topics)
        }

        return out.joined(separator: "\n") + "\n"
    }

    /// Emit the free-form body, forcing its leading H1 to the summary's title and
    /// dropping a participants section so it is not duplicated with the
    /// frontmatter `people:` list.
    private static func renderBody(_ summary: MeetingSummary) -> String {
        var lines = summary.body.components(separatedBy: "\n")
        dropLeadingBlanks(&lines)
        let title = summary.title.trimmingCharacters(in: .whitespaces)
        if !title.isEmpty {
            // Drop the model's own leading title, whether bare ("# Title") or
            // wrapped in a blockquote ("> # Title"), so the forced title is not
            // shadowed by a leftover duplicate heading.
            if leadingIsH1(lines.first) {
                lines.removeFirst()
                dropLeadingBlanks(&lines)
            }
            lines.insert(contentsOf: ["# \(title)", ""], at: 0)
        }
        stripParticipantsSection(&lines)
        var out = lines.joined(separator: "\n")
        if !out.hasSuffix("\n") { out += "\n" }
        return out
    }

    /// Whether a line is a level-one heading, tolerating a blockquote wrapper.
    private static func leadingIsH1(_ line: String?) -> Bool {
        guard let line else { return false }
        let stripped = TitleHygiene.stripBlockquoteMarker(
            line.trimmingCharacters(in: .whitespaces)
        )
        return stripped.hasPrefix("# ")
    }

    /// Remove a `## Participants` or `## Attendees` section (its heading and the
    /// bullet lines under it, up to the next heading or a non-list line) from the
    /// body. Participants live in the frontmatter `people:` list, so repeating
    /// them in the body is pure duplication. Only the first such section is
    /// removed; any surrounding blank line left behind is collapsed.
    private static func stripParticipantsSection(_ lines: inout [String]) {
        guard let headingIndex = lines.firstIndex(where: { isParticipantsHeading($0) }) else {
            return
        }
        var end = headingIndex + 1
        while end < lines.count {
            let trimmed = lines[end].trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("#") { break }                       // next heading
            if trimmed.isEmpty { end += 1; continue }                 // blank within the block
            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") { end += 1; continue }
            break                                                     // first non-list content
        }
        lines.removeSubrange(headingIndex..<end)
        // Collapse a blank gap the removal may have opened between two sections.
        if headingIndex > 0, headingIndex < lines.count,
           lines[headingIndex - 1].trimmingCharacters(in: .whitespaces).isEmpty,
           lines[headingIndex].trimmingCharacters(in: .whitespaces).isEmpty {
            lines.remove(at: headingIndex)
        }
    }

    private static func isParticipantsHeading(_ line: String) -> Bool {
        let trimmed = TitleHygiene.stripBlockquoteMarker(
            line.trimmingCharacters(in: .whitespaces)
        )
        guard trimmed.hasPrefix("## ") else { return false }
        let heading = String(trimmed.dropFirst(3))
            .trimmingCharacters(in: .whitespaces)
            .lowercased()
        return heading == "participants" || heading == "attendees"
    }

    private static func dropLeadingBlanks(_ lines: inout [String]) {
        while let first = lines.first,
              first.trimmingCharacters(in: .whitespaces).isEmpty {
            lines.removeFirst()
        }
    }

    private static func appendBulletSection(
        _ out: inout [String],
        heading: String,
        items: [String]
    ) {
        let kept = items.filter { !$0.isEmpty }
        guard !kept.isEmpty else { return }
        out.append("")
        out.append("## \(heading)")
        out.append("")
        for item in kept {
            out.append("- \(item)")
        }
    }

    private static func appendActionItems(
        _ out: inout [String],
        items: [MeetingSummary.ActionItem]
    ) {
        let kept = items.filter { !$0.task.isEmpty }
        guard !kept.isEmpty else { return }
        out.append("")
        out.append("## Action Items")
        out.append("")
        for item in kept {
            if let owner = item.owner, !owner.isEmpty {
                out.append("- **\(owner)**: \(item.task)")
            } else {
                out.append("- \(item.task)")
            }
        }
    }
}
