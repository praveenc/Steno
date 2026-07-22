## 1. Fix note-body duplication

- [x] 1.1 In `SummaryMarkdownRenderer.renderBody`, recognize and drop a leading H1 whether bare (`# Title`) or blockquoted (`> # Title`) before inserting the forced title
- [x] 1.2 In `SummaryMarkdownRenderer.renderBody`, strip a leading `## Participants` or `## Attendees` section (heading plus its bullet lines up to the next heading) from the body

## 2. Enrich the prompt

- [x] 2.1 Rewrite `SummaryPrompt.instruction()` to request the rich standalone structure (executive summary, background and context, per-topic context/discussion/outcomes, key-decisions rollup with rationale and dependencies, owner-grouped action items with completion criteria, optional strategic considerations, risks/open questions, announcements, appendix with metadata and FAQ), keeping the evidence-first, no-invented-data, proportionality, quote, and dedup rules and adding a self-review checklist; still request a `## Participants` list so the frontmatter is seeded

## 3. Tests

- [x] 3.1 Rendered body omits a `## Participants` section while the frontmatter still lists people (via `NoteFile.render`)
- [x] 3.2 A body opening with a blockquoted `> # Title` renders exactly one leading title, no duplicate
- [x] 3.3 A body with a bare `# Title` still renders one leading title (no regression)
- [x] 3.4 `MeetingSummary.fromMarkdown` still extracts participants for the frontmatter from a note whose body participants are later stripped
- [x] 3.5 The prompt instruction contains the rich-structure section cues and the no-invented-data rule
- [x] 3.6 Existing structured-render, participant-parse, and provider-decoding tests still pass

## 4. Verify and ship

- [x] 4.1 `swift build` and `swift test` green on the host
- [ ] 4.2 Sensitive-file check, then commit inside the git-ops container with a conventional message
- [ ] 4.3 Archive the change and update STATUS.md
