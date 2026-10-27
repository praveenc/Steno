## MODIFIED Requirements

### Requirement: Meeting identity and title
For an active meeting, Steno SHALL derive a stable meeting identifier and a human-readable display title from the meeting application's Accessibility tree, preferring a meaningful subject over generic user-interface labels. A per-platform fallback label that names only the platform (for example a bare "Webex Meeting") SHALL be treated as a generic label, not a meaningful subject, and SHALL NOT be persisted as the display title. A window title that names the meeting application's own chrome rather than the meeting (for example WebEx's "Webex multitasking floating window", or a bare "Webex") SHALL likewise be treated as generic, so it can neither become the display title nor act as a session-split signal when the application moves the meeting between its windows. A label that names a screen-share view rather than the meeting (for example Zoom's "Kyla Wisniewski's screen, selected" share tab, selected or not, including a name Zoom has truncated) SHALL likewise be treated as generic, so a screen share can neither title a meeting nor split it. When the application exposes more than one in-meeting window, Steno SHALL prefer a window whose title is a meaningful subject. A session that began under the safe default title SHALL adopt the first meaningful subject the meeting later exposes, without being split.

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

#### Scenario: A screen-share view label is generic
- **WHEN** the only title a reader finds is a Zoom screen-share view label such as "Kyla Wisniewski's screen, selected" or "Rodolfo Rodriguez...'s screen"
- **THEN** Steno uses the safe default title rather than persisting the label

#### Scenario: A screen share does not split the meeting
- **WHEN** a Zoom meeting's title alternates between its topic and a screen-share view label while the call continues
- **THEN** Steno keeps one session and one transcript for the whole call, recorded under the topic

#### Scenario: A capture that begins mid-share adopts the topic
- **WHEN** a Zoom session begins while the only title is a screen-share view label and the meeting later shows its topic
- **THEN** the same session continues and its transcript is recorded under the topic
