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

#### Scenario: The WebEx 46.9 caption window is recognized and read last
- **WHEN** a reader is given a WebEx node tree with a window whose children are only
  buttons, one of them naming closed captions, and no other caption layout has text
- **THEN** it identifies that window as the caption-controls window, never the meeting
  window or a floating overlay that carries caption text, does not treat it as the meeting
  window, and asks the screen-text reader for the meeting window's lines only after the
  panel and hub-cell readers return nothing, without reading the overlay; with no such
  window it reads the overlay and never asks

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
  unlabeled group of a window whose title names a huddle, including when the labeled
  container lives in a window other than the huddle window
- **THEN** it returns the ordered speaker and text lines, and returns no lines when the
  huddle has no caption content

#### Scenario: A Slack 4.53 huddle is found by its Leave Huddle button
- **WHEN** a reader is given Slack windows whose titles name a channel or a view rather than
  a huddle, and one of them holds a button described `Leave Huddle` or `Leave huddle` outside
  any list, outline, or table
- **THEN** it reports that window as an active huddle; a window titled `Huddle:` or
  `Huddle with` still wins, and with no such button and no huddle title it reports no meeting

#### Scenario: A Slack 4.53 huddle is titled from the bottom bar
- **WHEN** a Slack window holds a static text `Huddle in` or `Huddle with` (trimmed) followed
  by a static text naming the channel or person, and no window title names the huddle
- **THEN** the observation's title is `Huddle: ` and that name, whichever window the user is
  viewing, and an empty title when no such text exists

#### Scenario: Slack 4.53 overlay captions are read with their speakers
- **WHEN** a Slack window holds, outside any list, outline, or table, a group whose children are
  groups, each holding a name, a lone `:`, and text runs, or a single event text
- **THEN** the reader returns one line per caption group, in order, carrying the name as the
  speaker and the runs joined with single spaces, skips the event groups, and uses this only when
  no Transcript list yields lines

#### Scenario: Reading Slack captions writes no file
- **WHEN** a Slack reader is given a huddle node tree with no caption content
- **THEN** it returns no lines and writes nothing; only a live poll that finds a huddle with no
  caption lines writes the Slack diagnostic

#### Scenario: Slack transcript items are read as speaker and text
- **WHEN** a Slack `Transcript` list holds items of a name group and a text group, and a
  growing line's text group holds several runs (older text, a lone space, newer text)
- **THEN** each item reads as one line carrying its name as the speaker and its runs joined
  with single spaces as the text, the header item reads as nothing, and a run that looks like
  a name never starts a new line

#### Scenario: A lingering post-call window is not treated as an active meeting
- **WHEN** the only matching window is a post-call or browser state (for example a Slack
  "Huddle ended" or "Huddles" window)
- **THEN** the reader does not report an active meeting for it
