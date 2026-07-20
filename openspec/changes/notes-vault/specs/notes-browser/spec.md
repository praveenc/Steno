## ADDED Requirements

### Requirement: Obsidian-native note format
Steno SHALL write each meeting note as a Markdown file named
`YYYY-MM-DD <Title>.md` with a YAML frontmatter block recording the meeting
title, date, platform, the source transcript filename, and the people who took
part, followed by the rendered summary body. The people field SHALL be omitted
when no participants are known, and exactly one note SHALL be kept per transcript.

#### Scenario: Note is written with frontmatter
- **WHEN** a summary is written for a transcript
- **THEN** the note file is named with the meeting date and title, and its frontmatter records the title, date, platform, source transcript filename, and people

#### Scenario: People omitted when there are none
- **WHEN** a summary has no participants
- **THEN** the note frontmatter has no people field

#### Scenario: Same-day title collision is disambiguated
- **WHEN** two different meetings on the same day would produce the same note filename
- **THEN** the second note is given a time suffix so both notes are kept

#### Scenario: One note per transcript on re-summarize
- **WHEN** a transcript is re-summarized and its title changes
- **THEN** the earlier note file for that transcript is replaced rather than left as a duplicate

### Requirement: Find a note by its transcript source
Steno SHALL determine whether a transcript has a note, and locate that note, by
matching the transcript filename against the `source` recorded in each note's
frontmatter, because the note filename is not derivable from the transcript.

#### Scenario: Status reflects a matching note
- **WHEN** a note's frontmatter source matches a listed transcript
- **THEN** that meeting's row indicates a summary exists

#### Scenario: No matching note
- **WHEN** no note's frontmatter source matches a listed transcript
- **THEN** that meeting's row indicates no summary exists

#### Scenario: Open resolves the matched note
- **WHEN** the user opens a listed meeting's summary
- **THEN** the note whose frontmatter source matches the transcript is opened

### Requirement: Notes storage destination
Steno SHALL write and read notes in a chosen Obsidian vault when one is
configured, placing them in a `Steno` subfolder of the vault, and SHALL otherwise
use its own summaries folder. A change to the destination SHALL take effect for
notes written and read afterward.

#### Scenario: Vault destination
- **WHEN** a notes vault is configured
- **THEN** notes are written under the vault's Steno subfolder

#### Scenario: Default destination
- **WHEN** no notes vault is configured
- **THEN** notes are written in Steno's own summaries folder

#### Scenario: Change takes effect
- **WHEN** the user changes the notes destination
- **THEN** notes written and read afterward use the new location
