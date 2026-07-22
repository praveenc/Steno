## Why

Two defects and one quality gap in the generated notes:

1. Participants are printed twice: once in the frontmatter `people:` list (for Obsidian's
   People property and Dataview) and again as a `## Participants` bullet list in the note
   body. The body list carries no extra information (no roles, no links), so it is pure
   duplication.
2. The note body can open with a duplicated title: a plain `# Title` followed by a
   blockquoted `> # Title`. `SummaryMarkdownRenderer.renderBody` forces the leading H1 to
   the summary title, but it only recognizes a bare `# ` line, so a model that wrapped the
   heading in a blockquote leaves the blockquoted copy in place below the forced H1.
3. The summary is thinner than it should be. The current prompt asks for a flat
   `## Discussion` with topic sub-headings, an executive summary, decisions, action items,
   risks, and takeaways. A reference tool (NoteBuddy) run against the same transcript on
   the same class of backend produces a materially richer, standalone document:
   background-and-context, per-topic Context / Discussion / Decisions-and-Outcomes,
   strategic considerations, a decisions rollup with rationale and dependencies, grouped
   action items with completion criteria, open questions, announcements, and an appendix
   with meeting metadata and an FAQ. The richness comes from the prompt, not from a second
   model pass, so Steno can close most of the gap by strengthening its single prompt.

## What Changes

- Strip the participants list from the rendered note body. Participants are still parsed
  from the model output and still recorded in the frontmatter `people:` list, which stays
  the single, machine-queryable source. The body no longer repeats them.
- Fix the duplicated-title defect: `renderBody` recognizes and drops a leading H1 whether
  it is bare (`# Title`) or blockquoted (`> # Title`), so the forced H1 is never shadowed
  by a leftover copy.
- Replace the summarization prompt with a richer, NoteBuddy-inspired instruction that asks
  for a comprehensive standalone note: executive summary, background and context, detailed
  discussion topics (each with context, discussion, and decisions/outcomes), a key
  decisions rollup with rationale and dependencies, action items grouped by owner with
  completion criteria, and optional strategic considerations, risks/open questions,
  announcements, and an appendix with meeting metadata and an FAQ. The prompt keeps the
  evidence-first, no-invented-data, proportionality, quote-handling, and dedup rules, and
  ends with a self-review checklist. It still asks for a `## Participants` list so the
  frontmatter can be populated; that list is what the renderer strips from the body.
- No change to the note filename, the frontmatter schema, the transcript format, the
  provider abstraction, or how notes are matched to transcripts.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `transcript-summarization`: the rendered note SHALL NOT duplicate participants between
  frontmatter and body, SHALL NOT emit a duplicated title, and the summarization prompt
  SHALL request a richer, standalone note structure.

## Impact

- Code: `SummaryPrompt.instruction()` (richer prompt), `SummaryMarkdownRenderer.renderBody`
  (strip participants section, recognize a blockquoted leading H1),
  `MeetingSummary.fromMarkdown` (unchanged parse, still seeds participants for frontmatter).
- Tests: rendered body omits a `## Participants`/`## Attendees` section while frontmatter
  still lists people; a blockquoted leading title is not duplicated; existing
  structured-render and participant-parse tests still pass.
- User-visible: re-summarizing a meeting produces a richer note with participants only in
  the frontmatter and a single title. Existing notes are unaffected until re-summarized.
- Out of scope: MCP-based enrichment (calendar, people notes, task systems), per-attendee
  roles or wiki-links, and any second model pass. Steno's single-call, local-only
  summarization model is unchanged.
