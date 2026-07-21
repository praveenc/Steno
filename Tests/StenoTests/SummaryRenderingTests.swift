import Foundation
import Testing
@testable import StenoCore

@Suite("Summary Markdown rendering")
struct SummaryRenderingTests {
    private func fullSummary() -> MeetingSummary {
        MeetingSummary(
            title: "Weekly sync",
            overview: "The team reviewed progress and agreed next steps.",
            participants: ["Alice", "Bob"],
            keyPoints: ["Launch is on track", "One risk remains"],
            decisions: ["Ship on Friday"],
            actionItems: [
                .init(owner: "Alice", task: "Finalize the release notes"),
                .init(task: "Book the retro")
            ],
            followUps: ["Confirm the rollout window"],
            topics: ["Release", "Risks"]
        )
    }

    @Test("Full summary renders every section with a stable layout")
    func fullRender() {
        let md = SummaryMarkdownRenderer.render(fullSummary())
        #expect(md.hasPrefix("# Weekly sync\n"))
        #expect(md.contains("## Overview"))
        #expect(md.contains("## Participants"))
        #expect(md.contains("- Alice"))
        #expect(md.contains("## Key Points"))
        #expect(md.contains("## Decisions"))
        #expect(md.contains("- Ship on Friday"))
        #expect(md.contains("## Action Items"))
        #expect(md.contains("## Follow-ups"))
        #expect(md.contains("## Topics"))
        #expect(md.hasSuffix("\n"))
    }

    @Test("Action items render with and without an owner")
    func actionItemOwners() {
        let md = SummaryMarkdownRenderer.render(fullSummary())
        #expect(md.contains("- **Alice**: Finalize the release notes"))
        #expect(md.contains("- Book the retro"))
    }

    @Test("Empty optional sections are omitted, not emitted as empty headings")
    func emptySectionsOmitted() {
        let sparse = MeetingSummary(title: "Quick chat", overview: "Nothing decided.")
        let md = SummaryMarkdownRenderer.render(sparse)
        #expect(md.contains("# Quick chat"))
        #expect(md.contains("## Overview"))
        #expect(!md.contains("## Participants"))
        #expect(!md.contains("## Key Points"))
        #expect(!md.contains("## Decisions"))
        #expect(!md.contains("## Action Items"))
        #expect(!md.contains("## Follow-ups"))
        #expect(!md.contains("## Topics"))
    }

    @Test("Overview is omitted when empty")
    func overviewOmitted() {
        let noOverview = MeetingSummary(title: "Title only", overview: "", keyPoints: ["A point"])
        let md = SummaryMarkdownRenderer.render(noOverview)
        #expect(!md.contains("## Overview"))
        #expect(md.contains("## Key Points"))
    }

    @Test("Rendering is deterministic")
    func deterministic() {
        let s = fullSummary()
        #expect(SummaryMarkdownRenderer.render(s) == SummaryMarkdownRenderer.render(s))
    }

    @Test("A body-bearing summary renders the body and forces the title H1")
    func bodyRender() {
        let s = MeetingSummary(
            title: "Captured Title",
            participants: ["Alice"],
            body: "# Model Title\n\n## Executive Summary\nWe did things.\n"
        )
        let md = SummaryMarkdownRenderer.render(s)
        #expect(md.hasPrefix("# Captured Title\n"))
        #expect(!md.contains("# Model Title"))
        #expect(md.contains("## Executive Summary"))
        #expect(md.contains("We did things."))
        #expect(md.hasSuffix("\n"))
    }

    @Test("A body with no title override keeps its own H1")
    func bodyKeepsOwnH1() {
        let s = MeetingSummary(title: "", body: "# Model Title\n\nContent.\n")
        let md = SummaryMarkdownRenderer.render(s)
        #expect(md.hasPrefix("# Model Title\n"))
    }

    @Test("A blockquoted title and participants heading are still read")
    func fromMarkdownReadsBlockquotedHeadings() {
        let md = "> # Bedrock Governance Sync\n\n> ## Participants\n> - Ada\n> - Bo\n\nBody.\n"
        let s = MeetingSummary.fromMarkdown(md)
        #expect(s.title == "Bedrock Governance Sync")
        #expect(s.participants == ["Ada", "Bo"])
    }

    @Test("MeetingSummary round-trips through JSON")
    func jsonRoundTrip() throws {
        let s = fullSummary()
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(MeetingSummary.self, from: data)
        #expect(back == s)
    }
}
