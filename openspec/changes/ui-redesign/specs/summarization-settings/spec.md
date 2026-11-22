## MODIFIED Requirements

### Requirement: Readable Settings composition
Each Settings section SHALL retain its existing controls while presenting a clear page hierarchy, consistent section rhythm, and a readable maximum content width at large window sizes.
Settings SHALL be a page in the main window's detail column with a section picker for General, AI Provider, and Advanced above one grouped form; the Library sidebar SHALL stay in place, so the window never holds a second navigation rail.
General SHALL hold capture, the summary mode, and notes storage; AI Provider SHALL hold the provider, model, credentials, and endpoint details; Advanced SHALL hold the summarization log and the guided setup.
Labels, values, and related actions SHALL remain aligned and visually grouped, with help text in section footers rather than in rows between controls, and Settings SHALL open with no text field focused.
There SHALL be no Done button: selecting a Library item or pressing the sidebar's Settings button again returns to the meeting list.

#### Scenario: Settings opens in a wide window
- **WHEN** the user opens any Settings section in a wide main window
- **THEN** the form remains at a readable width and its sections do not stretch controls and helper text across the entire detail pane

#### Scenario: Settings opens at minimum size
- **WHEN** the main window is at its supported minimum size
- **THEN** the section picker and every existing setting remain readable and operable without overlapping labels, fields, or buttons

#### Scenario: User changes Settings category
- **WHEN** the user selects General, AI Provider, or Advanced in the section picker
- **THEN** the selected section is clearly indicated and its existing controls replace the form without opening another window

#### Scenario: Settings opens without a focused field
- **WHEN** the Settings page appears
- **THEN** no text field has keyboard focus or selected text

#### Scenario: User leaves Settings
- **WHEN** the user selects a Library item or presses the sidebar's Settings button while Settings shows
- **THEN** the meeting list shows again
