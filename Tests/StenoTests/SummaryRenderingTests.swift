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

    @Test("MeetingSummary round-trips through JSON")
    func jsonRoundTrip() throws {
        let s = fullSummary()
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(MeetingSummary.self, from: data)
        #expect(back == s)
    }
}
