## MODIFIED Requirements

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

#### Scenario: Zoom 7.2.2 caption cells carry the speaker as text
- **WHEN** a reader is given Zoom's closed-caption `AXTable` whose cells hold no speaker image
  and two static texts, the speaker's name first and the caption last
- **THEN** it returns one caption line per row carrying that name as the speaker and the last
  static text as the caption

#### Scenario: A Zoom caption cell with one static text has no speaker
- **WHEN** a Zoom caption cell holds a single static text and no speaker image
- **THEN** the reader returns that text as the caption with no speaker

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
