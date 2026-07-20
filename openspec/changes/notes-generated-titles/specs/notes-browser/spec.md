## ADDED Requirements

### Requirement: Prefer the generated meeting title
When a meeting has a summary, the Notes surface SHALL display the summary's generated title in place of the transcript's file-derived identifier. When no summary exists, or the generated title is empty or a generic label, the Notes surface SHALL fall back to the file-derived title.

#### Scenario: A summarized meeting shows its generated title
- **WHEN** a listed meeting has a summary whose title is a usable, non-generic title
- **THEN** the row shows that generated title instead of the file-derived identifier

#### Scenario: Without a summary the file-derived title is shown
- **WHEN** a listed meeting has no summary
- **THEN** the row shows the title derived from the transcript file name

#### Scenario: A generic generated title is ignored
- **WHEN** a summarized meeting's generated title is empty or a generic label
- **THEN** the row falls back to the file-derived title rather than showing a generic label
