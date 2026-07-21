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

    /// Emit the free-form body, forcing its leading H1 to the summary's title.
    private static func renderBody(_ summary: MeetingSummary) -> String {
        var lines = summary.body.components(separatedBy: "\n")
        dropLeadingBlanks(&lines)
        let title = summary.title.trimmingCharacters(in: .whitespaces)
        if !title.isEmpty {
            if lines.first?.hasPrefix("# ") == true {
                lines.removeFirst()
                dropLeadingBlanks(&lines)
            }
            lines.insert(contentsOf: ["# \(title)", ""], at: 0)
        }
        var out = lines.joined(separator: "\n")
        if !out.hasSuffix("\n") { out += "\n" }
        return out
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
