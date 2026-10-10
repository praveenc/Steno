## MODIFIED Requirements

### Requirement: Live transcript capture
While a meeting is active and Accessibility permission is granted, Steno SHALL read the meeting's live caption or transcript text from the Accessibility tree on a debounced interval and SHALL append only newly appeared text to the current session, without duplicating text already captured. Meeting-information rows the application shows in the same window (for example "Access Code: ...", "Host: ...", "Meeting number: ...") SHALL NOT be read as caption text. Messages in the meeting's chat panel SHALL NOT be read as caption text. When a WebEx meeting shows its captions in a window that exposes no caption text through Accessibility, Steno SHALL read the captions from that window's on-screen text, only after every Accessibility caption reader has found nothing, only from that window, and only with the macOS Screen Recording permission, which Steno SHALL request at most once per launch. Without that permission Steno SHALL capture nothing from that window and SHALL otherwise behave as if the fallback did not exist.

#### Scenario: New caption line appears
- **WHEN** a new line of caption text appears in the meeting application
- **THEN** Steno appends exactly that line to the current session once

#### Scenario: Caption element re-read unchanged
- **WHEN** Steno re-reads the caption element and its text has not changed
- **THEN** Steno appends nothing to the current session

#### Scenario: A meeting-information row is not a caption
- **WHEN** the meeting window shows a row such as "Access Code: 24820641177" and no caption text
- **THEN** Steno captures no line from that row

#### Scenario: A chat message is not a caption
- **WHEN** the WebEx meeting window shows a chat message, whether its text reads "pulled into another call" or "Peter M. O’Donnell (AWS): gtg ttys", and no caption text
- **THEN** Steno captures no line from the chat panel

#### Scenario: WebEx captions with no Accessibility text are read from the screen
- **WHEN** WebEx shows captions in a caption window whose only Accessibility children are its buttons, no Accessibility caption reader finds text, and Screen Recording is granted
- **THEN** Steno recognizes the window's "Name: text" lines and appends them to the session, collapsing a line that grows across reads into one line

#### Scenario: The screen-text fallback without Screen Recording
- **WHEN** the same caption window is present and Screen Recording is not granted
- **THEN** Steno asks for the permission at most once per launch and captures nothing from that window

### Requirement: Deterministic caption extraction contract
The per-platform Accessibility readers SHALL derive their captions, meeting-active
signal, title, meeting identifier, and (where the platform exposes one) elapsed-since-join
timer as a deterministic function of the Accessibility node tree they are given,
independent of any live process. Each reader SHALL be exercisable against an in-memory
node tree so its output for a known meeting UI layout is verifiable without a running
meeting. Refactoring the readers to read through this seam SHALL NOT change what is
captured at runtime.

#### Scenario: Zoom caption table is read into ordered speaker and text lines
- **WHEN** a reader is given a node tree containing Zoom's closed-caption `AXTable` with
  rows of speaker-image and static-text cells
- **THEN** it returns one caption line per row, in row order, each carrying the row's
  speaker and text

#### Scenario: Zoom meeting stays active during a screen share
- **WHEN** the node tree has no meeting window and no caption table but still exposes the
  connected-time signal
- **THEN** the reader reports the Zoom meeting as active

#### Scenario: WebEx captions are read from the panel, hub cells, or overlay
- **WHEN** a reader is given a WebEx node tree in any one of the three known caption
  layouts (the structured Captions panel, the unified-hub `AXCell` rows, or the floating
  overlay)
- **THEN** it returns the same ordered speaker and text lines for that layout, preferring
  the panel, then hub cells, then the overlay

#### Scenario: The WebEx 46.9 caption window is recognized and read last
- **WHEN** a reader is given a WebEx node tree with a window whose children are only
  buttons, one of them naming closed captions, and no other caption layout has text
- **THEN** it identifies that window as the caption window, never the meeting window or a
  floating overlay that carries caption text, and asks the screen-text reader for its
  lines only after the panel, hub-cell, and overlay readers return nothing; with no such
  window it never asks

#### Scenario: WebEx call duration is read as the elapsed-since-join timer
- **WHEN** a reader is given a WebEx meeting window containing a static text labeled
  `Call duration` whose value is an `MM:SS` or `H:MM:SS` clock
- **THEN** the observation carries that clock as elapsed-since-join seconds, so the
  coordinator's connected-time reset can split back-to-back WebEx meetings that share a
  title; when no such text exists the observation carries no elapsed value

#### Scenario: WebEx call duration marks the window as in-meeting
- **WHEN** a WebEx window exposes the `Call duration` static text but none of the toolbar
  buttons the reader otherwise looks for
- **THEN** the reader still treats it as a meeting window

#### Scenario: Slack captions are read from a labeled container or a combined-caption fallback
- **WHEN** a reader is given a Slack huddle node tree whose captions are in a labeled
  Transcript or Captions container, or rendered as combined "Speaker: text" leaves in an
  unlabeled group, including when that container lives in a window other than the huddle
  window
- **THEN** it returns the ordered speaker and text lines, and returns no lines when the
  huddle has no caption content

#### Scenario: A lingering post-call window is not treated as an active meeting
- **WHEN** the only matching window is a post-call or browser state (for example a Slack
  "Huddle ended" or "Huddles" window)
- **THEN** the reader does not report an active meeting for it
