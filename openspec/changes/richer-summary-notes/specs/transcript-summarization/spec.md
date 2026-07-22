## MODIFIED Requirements

### Requirement: Meeting summary model and Markdown rendering
Steno SHALL represent a summary as a structured value (title, overview, participants, key points, decisions, action items with optional owners, and follow-ups, with optional topics) and SHALL render that value to Markdown deterministically, so that the on-disk format is owned by Steno rather than by the model. When a provider returns a free-form Markdown note, Steno SHALL render that note as the body with a single leading title and SHALL NOT duplicate the participants between the frontmatter and the body.

#### Scenario: Structured summary renders to Markdown
- **WHEN** a structured meeting summary is rendered
- **THEN** the output is Markdown with a stable section layout derived only from the summary's fields

#### Scenario: Empty sections are omitted
- **WHEN** a summary has no items for an optional section
- **THEN** the rendered Markdown omits that section rather than emitting an empty heading

#### Scenario: Participants appear only in the frontmatter
- **WHEN** a free-form Markdown note that contains a `## Participants` (or `## Attendees`) list is rendered
- **THEN** the participants are recorded in the frontmatter `people:` list and the rendered body does not contain a participants section

#### Scenario: The note has a single title
- **WHEN** a free-form note body opens with a title, whether a bare `# Title` or a blockquoted `> # Title`
- **THEN** the rendered note has exactly one leading title, matching the frontmatter title, with no duplicated heading beneath it

## ADDED Requirements

### Requirement: Rich standalone note structure
The summarization prompt SHALL request a comprehensive, standalone meeting note intended to be understandable by a reader who was not present. The requested structure SHALL include an executive summary, background and context, detailed discussion topics (each with what prompted the topic, the discussion, and its decisions or outcomes), a consolidated key-decisions rollup that records rationale and dependencies, and action items grouped by owner with a deadline (or an explicit TBD) and completion criteria. The prompt SHALL additionally request, only when the transcript supports them, strategic considerations, risks and open questions, announcements, and an appendix with meeting metadata and a short FAQ. The prompt SHALL retain the evidence-first rules: use only what the transcript supports, attribute points to the people who said them, preserve vivid statements as attributed verbatim quotes, scale depth to substance, omit sections with no content, and perform a final self-review for completeness and for action items that lack an owner or deadline.

#### Scenario: Prompt requests the rich structure
- **WHEN** Steno builds the summarization instruction for any provider
- **THEN** the instruction requests an executive summary, background and context, per-topic discussion with decisions or outcomes, a key-decisions rollup, and owner-grouped action items, and instructs the model to omit sections without content and to avoid inventing anything

#### Scenario: Short meeting does not sprout empty sections
- **WHEN** a transcript supports only a subset of the requested sections
- **THEN** the produced note includes only the sections with content, without empty headings or filler
