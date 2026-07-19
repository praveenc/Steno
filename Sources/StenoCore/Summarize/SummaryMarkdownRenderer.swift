import Foundation

/// Renders a `MeetingSummary` to Markdown deterministically.
///
/// The layout is fixed and derived only from the summary's fields, so the
/// on-disk format never depends on model wording. Optional sections with no
/// items are omitted rather than emitted as empty headings. Rendering the same
/// value always produces the same output, which keeps it unit testable and lets
/// the later notes-vault stage parse a known shape.
enum SummaryMarkdownRenderer {
    static func render(_ summary: MeetingSummary) -> String {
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
