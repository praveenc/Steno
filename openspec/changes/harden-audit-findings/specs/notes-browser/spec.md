## MODIFIED Requirements

### Requirement: Obsidian-native note format
Steno SHALL write each meeting note as a Markdown file named
`YYYY-MM-DD <Title>.md` with a YAML frontmatter block recording the meeting
title, date, platform, the source transcript filename, and the people who took
part, followed by the rendered summary body. The people field SHALL be omitted
when no participants are known, and exactly one note SHALL be kept per transcript.
A note SHALL never overwrite a note that belongs to a different transcript: when the
preferred filename and its time-suffixed form are both taken by other transcripts'
notes, Steno SHALL keep probing (a numeric suffix) until a free path is found. Note
writes SHALL be atomic, so a reader never observes a partially written note.

#### Scenario: Note is written with frontmatter
- **WHEN** a summary is written for a transcript
- **THEN** the note file is named with the meeting date and title, and its frontmatter records the title, date, platform, source transcript filename, and people

#### Scenario: People omitted when there are none
- **WHEN** a summary has no participants
- **THEN** the note frontmatter has no people field

#### Scenario: Same-day title collision is disambiguated
- **WHEN** two different meetings on the same day would produce the same note filename
- **THEN** the second note is given a time suffix so both notes are kept

#### Scenario: A third same-title note in the same minute is still kept
- **WHEN** a third different transcript would produce a filename whose base and time-suffixed forms are both already taken by other transcripts' notes
- **THEN** the third note is written to a further-disambiguated path and neither existing note is overwritten

#### Scenario: One note per transcript on re-summarize
- **WHEN** a transcript is re-summarized and its title changes
- **THEN** the earlier note file for that transcript is replaced rather than left as a duplicate
