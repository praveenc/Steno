## Context

Steno summarizes a transcript with one model call through a provider abstraction (kiro-cli
by default). The shared `SummaryPrompt.instruction()` asks the model for a free-form
Markdown note; `MeetingSummary.fromMarkdown` takes the whole note as the body, extracts the
first H1 as the title and a `## Participants`/`## Attendees` list as `participants`;
`NoteFile.render` writes YAML frontmatter (including `people:` from `participants`) then the
body via `SummaryMarkdownRenderer.renderBody`, which forces the body's leading H1 to match
the frontmatter title.

The reference tool NoteBuddy produces much richer notes from the same class of transcript.
Its richness is not a second summarization pass: it is a detailed prompt (an XML spec with
11 sections, per-topic Context/Discussion/Outcomes, proportionality and quote rules, and a
self-review checklist) plus post-write MCP enrichment (calendar, people, tasks). The
enrichment is out of scope for Steno's local-only, single-process model; the prompt is not.

## Goals / Non-Goals

**Goals:**
- Remove the participants duplication (frontmatter and body).
- Remove the duplicated-title defect (a leftover blockquoted H1 under the forced H1).
- Raise summary quality to approach NoteBuddy by strengthening the single prompt.

**Non-Goals:**
- No MCP enrichment, no calendar/people/task integration, no wiki-links or per-attendee
  roles.
- No second model pass. One call stays the model.
- No change to the frontmatter schema, filename, transcript format, provider protocol, or
  note-to-transcript matching.

## Decisions

### Participants live only in the frontmatter
The `people:` frontmatter list is the machine-queryable source Obsidian and Dataview read.
The body's `## Participants` bullet list adds nothing (no roles, no links) so it is pure
duplication. `renderBody` strips a leading `## Participants` or `## Attendees` section (its
heading and the bullet lines under it, up to the next heading) from the body before
emitting it. Parsing is unchanged: `fromMarkdown` still reads that section to populate
`participants`, so the frontmatter is still filled; only the body copy is dropped.

The prompt still asks the model to emit a `## Participants` list, precisely so the parse can
seed the frontmatter. Asking the model to omit it would remove the frontmatter source; far
simpler to keep asking for it and strip it at render.

### Recognize a blockquoted leading H1
`renderBody` forces the body's first heading to the frontmatter title so the two never
disagree. It currently drops a leading bare `# Title` before inserting the forced title, but
a model sometimes emits `> # Title` (a blockquoted heading). That blockquoted copy is not
recognized, so it survives below the forced H1 as a duplicate. The fix: when checking the
first non-blank line, strip a leading blockquote marker (reusing
`TitleHygiene.stripBlockquoteMarker`) before testing for `# `, and drop that line too. This
mirrors how `fromMarkdown.firstH1` and `NoteFile.title` already tolerate a blockquoted
heading, so the three stay consistent.

### Richer prompt, same contract
`SummaryPrompt.instruction()` is rewritten to request a comprehensive standalone note:

- Executive summary (short, the only summary).
- Background and context (why the meeting happened, prior threads, enough for a reader who
  was not present).
- Detailed discussion topics, one sub-section per substantive topic, each with what
  prompted it, the discussion (data points, positions, tools, quotes with attribution), and
  decisions/outcomes (or "Informational, no decisions").
- A key-decisions rollup with rationale and dependencies.
- Action items grouped by owner, each with a deadline (or TBD) and completion criteria.
- Optional: strategic considerations, risks and open questions, announcements, and an
  appendix with meeting metadata and a short FAQ.

It keeps the existing hard rules (evidence-first, no invented data, attribute to real
speakers, preserve vivid quotes verbatim, omit empty sections, no filler), adds a
proportionality rule (scale depth to substance), and ends with a brief self-review
checklist (every fact/decision/commitment captured; every action item has an owner and
deadline). The output is still a single Markdown note with no code fences and no JSON, so
`SummaryDecoding` and every provider are unchanged. The note still opens with `# <title>`
and includes `## Participants`, so title and participant extraction are unaffected.

The renderer still omits empty sections, so a short meeting does not sprout empty
NoteBuddy-style headings: the model is told to omit sections with no content, and any
`## Participants` block is stripped regardless.

## Risks / Trade-offs

- A richer prompt yields longer notes and more output tokens per summary. This is the
  intended trade for quality; kiro-cli is the default backend and is not billed per token
  by Steno. The subprocess timeout added earlier bounds a runaway call.
- Stripping the body participants relies on the model using a `## Participants` or
  `## Attendees` heading. If a model invents a different heading, the parse already would
  not have populated the frontmatter either, so behavior degrades consistently (participants
  absent from both), not into a new duplication. The prompt explicitly asks for
  `## Participants`, so this is the expected path.
- A model could still emit a stray second H1 deeper in the body; the renderer only
  normalizes the leading one. That matches today's behavior and is not a duplication of the
  title at the top, which is what users see; deeper headings are legitimate content.
