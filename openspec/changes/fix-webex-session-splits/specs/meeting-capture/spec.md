## MODIFIED Requirements

### Requirement: Meeting identity and title
For an active meeting, Steno SHALL derive a stable meeting identifier and a human-readable display title from the meeting application's Accessibility tree, preferring a meaningful subject over generic user-interface labels. A per-platform fallback label that names only the platform (for example a bare "Webex Meeting") SHALL be treated as a generic label, not a meaningful subject, and SHALL NOT be persisted as the display title. A window title that names the meeting application's own chrome rather than the meeting (for example WebEx's "Webex multitasking floating window", or a bare "Webex") SHALL likewise be treated as generic, so it can neither become the display title nor act as a session-split signal when the application moves the meeting between its windows. When the application exposes more than one in-meeting window, Steno SHALL prefer a window whose title is a meaningful subject. A session that began under the safe default title SHALL adopt the first meaningful subject the meeting later exposes, without being split.

#### Scenario: Meaningful title available
- **WHEN** the meeting exposes a meaningful subject in its Accessibility tree
- **THEN** Steno records that subject as the display title

#### Scenario: Only a generic label available
- **WHEN** the only title the Accessibility tree exposes is a generic user-interface string
- **THEN** Steno uses a safe default title rather than persisting the generic label

#### Scenario: A platform-only fallback label is treated as generic
- **WHEN** a reader can find no meaningful window title and falls back to a label that names only the platform, such as "Webex Meeting"
- **THEN** Steno uses the safe default title rather than persisting the platform-only label, so the label cannot stand in as a real subject or act as a meeting's only session-split signal

#### Scenario: The meeting moving between windows does not split it
- **WHEN** a WebEx meeting alternates between its main window, titled with the meeting subject, and its multitasking floating window, while the call continues
- **THEN** Steno keeps one session and one transcript for the whole call

#### Scenario: The subject window is preferred
- **WHEN** WebEx exposes both a chrome-titled in-meeting window and a window titled with the meeting subject
- **THEN** Steno reads the title, and searches for captions first, in the subject window

#### Scenario: A fallback-titled session adopts the real title
- **WHEN** a session began while only a generic title was available and the meeting later exposes a meaningful subject
- **THEN** the same session continues and its transcript is recorded under that subject

### Requirement: Live transcript capture
While a meeting is active and Accessibility permission is granted, Steno SHALL read the meeting's live caption or transcript text from the Accessibility tree on a debounced interval and SHALL append only newly appeared text to the current session, without duplicating text already captured. Meeting-information rows the application shows in the same window (for example "Access Code: ...", "Host: ...", "Meeting number: ...") SHALL NOT be read as caption text.

#### Scenario: New caption line appears
- **WHEN** a new line of caption text appears in the meeting application
- **THEN** Steno appends exactly that line to the current session once

#### Scenario: Caption element re-read unchanged
- **WHEN** Steno re-reads the caption element and its text has not changed
- **THEN** Steno appends nothing to the current session

#### Scenario: A meeting-information row is not a caption
- **WHEN** the meeting window shows a row such as "Access Code: 24820641177" and no caption text
- **THEN** Steno captures no line from that row
