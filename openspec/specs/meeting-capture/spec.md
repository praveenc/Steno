# meeting-capture Specification

## Purpose
TBD - created by archiving change capture-meetings. Update Purpose after archive.
## Requirements
### Requirement: Accessibility authorization
Steno SHALL require the macOS Accessibility permission before capturing, SHALL detect whether it is currently granted, and SHALL guide the user to grant it when it is not. Capture SHALL NOT start until the permission is granted.

#### Scenario: Permission not yet granted
- **WHEN** Accessibility permission is not granted
- **THEN** the capture status indicator shows a grant affordance that opens the macOS Accessibility settings pane, and capture does not start

#### Scenario: Permission granted
- **WHEN** Accessibility permission is granted
- **THEN** Steno enables capture and begins watching automatically

### Requirement: Supported platform detection
Steno SHALL detect an active meeting in Zoom, Cisco WebEx, or Slack by inspecting the running applications and their Accessibility trees, and SHALL identify which platform the active meeting belongs to.

#### Scenario: Active Zoom meeting detected
- **WHEN** Zoom is running with an active meeting whose live transcript is visible
- **THEN** Steno reports a meeting as active and identifies the platform as Zoom

#### Scenario: No supported meeting present
- **WHEN** no supported application has an active meeting
- **THEN** Steno reports that no meeting is active and does not create a session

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

### Requirement: Capture session lifecycle
Steno SHALL begin a capture session when a meeting becomes active and SHALL end it when the meeting ends, the meeting application exits, or a new meeting is detected. A leave-then-rejoin of the same meeting within a configurable grace window SHALL continue the same session rather than starting a new one.

A new meeting SHALL be detected by any of: the meeting platform changing; the meeting identity changing to a different non-empty identifier; the meeting title changing from one non-empty title to a different non-empty title; or, for a platform that exposes an elapsed-since-join timer, that timer resetting, which is inferred when the timer drops by at least a threshold amount (60 seconds) from a substantial prior value (not on any smaller decrease, and regardless of the exact new value, since a new meeting's first readable timer value is often tens of seconds to a couple of minutes rather than near zero), so that parse jitter or an early-meeting dip does not split a single meeting while a genuine new join still does. These signals SHALL split two back-to-back meetings into separate transcripts even when the meeting identifier is empty, without splitting a single continuous meeting. A platform that exposes only a title (no stable identifier and no elapsed timer) relies on the title-change signal alone, so two back-to-back meetings on that platform that share a title are not split.

For a platform that reports whether its capture process is still running, a meeting SHALL be considered active while that platform's own process runs even when the meeting window and captions are momentarily out of reach (for example a popped-out floating video window during a screen share or minimize), held on a longer process-running grace, so that a single meeting is not split when the main meeting window is temporarily unreachable. Only the process of the platform that produced the active session SHALL hold it; another platform's idle application SHALL NOT keep a finished session open. The process-running grace SHALL be at least as long as the configured ordinary grace window, so a screen share can never end a meeting sooner than a closed application would. A platform that does not report a running capture process is held on the ordinary grace window instead.

#### Scenario: Meeting ends
- **WHEN** an active meeting ends or its application exits
- **THEN** Steno ends the session and finalizes its transcript file

#### Scenario: Brief leave and rejoin
- **WHEN** the user leaves the meeting and rejoins the same meeting within the grace window
- **THEN** Steno continues capturing into the same session and the same file

#### Scenario: A meeting stays active while the video is floating during a screen share
- **WHEN** the platform reports its capture process is still running while the meeting video pops out to a floating window during a screen share or minimize, so the main meeting window and captions are out of reach
- **THEN** Steno keeps the session active and does not split the transcript, resuming caption capture when the full window returns

#### Scenario: A different meeting starts
- **WHEN** a meeting with a different non-empty identifier becomes active
- **THEN** Steno ends the previous session and begins a new one

#### Scenario: A meeting on a different platform starts
- **WHEN** an active session's platform is one meeting application and the next observation comes from a different meeting application, even with an empty identifier and the same or a generic title
- **THEN** Steno ends the previous session and begins a new one, so the second platform's captions never land in the first platform's transcript

#### Scenario: Back-to-back meetings with empty identifiers split by the connected-time reset
- **WHEN** one meeting ends and another begins within the grace window, both with an empty identifier, and the platform's elapsed-since-join timer drops by a large amount from a substantial prior value on the new join
- **THEN** Steno ends the first session and begins a new one, producing two separate transcripts

#### Scenario: A drop of exactly the threshold splits
- **WHEN** the elapsed-since-join timer drops by exactly the threshold amount from a substantial prior value
- **THEN** Steno treats it as a new join and splits, while a drop one second smaller does not

#### Scenario: A back-to-back join whose first readable timer value is not near zero still splits
- **WHEN** the new meeting's first readable elapsed-since-join value is tens of seconds to a couple of minutes (because of join latency, timer render delay, or a screen share hiding the timer), following a substantial prior value
- **THEN** Steno detects the large drop and splits the transcript

#### Scenario: Back-to-back meetings split by a title change
- **WHEN** the active meeting's non-empty title changes to a different non-empty title
- **THEN** Steno ends the previous session and begins a new one

#### Scenario: A title-only platform does not split two same-titled meetings
- **WHEN** a platform that exposes no stable identifier and no elapsed timer runs two back-to-back meetings that carry the same non-empty title, within the grace window
- **THEN** Steno cannot detect a new meeting from the title alone and continues one session, because the title-change signal is the only one available to that platform

#### Scenario: A single meeting is not split by normal timer advancement
- **WHEN** an active meeting continues and its elapsed-since-join timer increases across polls
- **THEN** Steno continues the same session and does not split the transcript

#### Scenario: A mid-meeting reconnect does not split the session
- **WHEN** the meeting reconnects mid-session and the elapsed-since-join timer keeps counting from the original join rather than dropping
- **THEN** Steno continues the same session and does not split the transcript

#### Scenario: Another platform's idle application does not hold a finished session
- **WHEN** a session on a platform that does not report a running process (or whose process has exited) loses its meeting, while a different platform's application is open with no meeting
- **THEN** Steno holds the session only for the ordinary grace window, not the process-running grace, and ends it when that window passes

#### Scenario: The process grace never undercuts the configured grace
- **WHEN** the user has set the ordinary grace window longer than the built-in process-running grace and a meeting's window becomes unreachable while its process runs
- **THEN** Steno holds the session for at least the configured grace window

### Requirement: Transcript file output
Each capture session SHALL be written to a single plain-text file in a dedicated capture directory, named with the platform, the meeting identifier, and the session start timestamp, so a later processing stage can find and consume it. Updates to the transcript file SHALL be atomic: the file path SHALL always resolve to a complete transcript, either the previous full state or the new full state, and SHALL NOT be observable in a partially written state, so an interrupted write never corrupts the transcript.

#### Scenario: Session start creates one file
- **WHEN** a capture session begins
- **THEN** Steno creates exactly one transcript file named for the platform, meeting identifier, and session start time

#### Scenario: Lines append in order
- **WHEN** the session is active and new transcript text is captured
- **THEN** Steno appends that text to the session's single file in the order it was captured

#### Scenario: An update to shorter content leaves no stale remainder
- **WHEN** the deduplicated transcript is rewritten to content shorter than what is already on disk
- **THEN** the file contains exactly the new content with no leftover bytes from the previous longer state

#### Scenario: A reader never sees a partial transcript
- **WHEN** the transcript is updated while another process reads the file by path
- **THEN** the reader observes either the complete previous transcript or the complete new transcript, never a mix of both

### Requirement: Automatic capture on launch
Steno SHALL begin watching for meetings automatically when it launches, without requiring the user to start capture manually, provided Accessibility permission is granted. Watching SHALL persist for the running app regardless of which surface is shown. When Accessibility permission is not granted at launch, Steno SHALL remain in the needs-permission state and SHALL NOT start capturing. A setting SHALL let the user disable automatic watching on launch; it SHALL default to enabled.

#### Scenario: Watching starts on launch
- **WHEN** Steno launches with Accessibility permission granted and automatic watching enabled
- **THEN** Steno begins watching for meetings without the user starting capture manually

#### Scenario: Permission not granted at launch
- **WHEN** Steno launches and Accessibility permission is not granted
- **THEN** Steno stays in the needs-permission state and does not start watching

#### Scenario: Automatic watching disabled
- **WHEN** Steno launches with automatic watching disabled
- **THEN** Steno does not start watching on launch

#### Scenario: Watching survives surface changes
- **WHEN** watching is active and the user switches to the Notes or Settings surface
- **THEN** Steno keeps watching and continues to capture and summarize meetings

### Requirement: Configurable grace window
The leave and rejoin grace window SHALL default to 60 seconds and SHALL be configurable by the user from Settings within a bounded range of 30 to 180 seconds. A change to the grace window SHALL apply to the running capture without requiring a relaunch and SHALL persist across launches.

#### Scenario: Default grace window
- **WHEN** Steno runs without a stored grace window preference
- **THEN** it uses a 60 second leave and rejoin grace window

#### Scenario: User changes the grace window
- **WHEN** the user sets a new grace window value in Settings
- **THEN** the running capture uses the new value and the value persists to the next launch

#### Scenario: Grace window stays in range
- **WHEN** a stored or entered grace window value falls outside 30 to 180 seconds
- **THEN** Steno clamps it into that range

### Requirement: Automatic watching and resume
Steno SHALL watch for meetings without a manual start control. When Accessibility permission is granted and automatic watching is enabled, Steno SHALL be watching. When permission is not granted at launch, Steno SHALL resume watching automatically once permission transitions to granted, without a relaunch and without a manual action. Enabling the automatic-watching setting while the app is running SHALL start watching, and disabling it SHALL stop watching and SHALL finalize any active capture session, so the status never reports a recording while nothing is being watched and a later start never continues a stale transcript.

#### Scenario: Permission granted after launch
- **WHEN** Steno launched without Accessibility permission and the user later grants it
- **THEN** Steno resumes watching automatically without the user starting capture manually

#### Scenario: Enabling watching while running
- **WHEN** automatic watching is off and the user turns it on in Settings
- **THEN** Steno starts watching immediately, provided permission is granted

#### Scenario: Disabling watching while running
- **WHEN** watching is active and the user turns automatic watching off in Settings
- **THEN** Steno stops watching

#### Scenario: Disabling watching during a meeting finalizes the session
- **WHEN** a meeting is being captured and the user turns automatic watching off
- **THEN** Steno finalizes the transcript, writes its sidecar, publishes the saved transcript, and reports an idle status; turning watching back on begins a fresh session

### Requirement: Persistent capture status indicator
Steno SHALL present a capture status indicator that is visible and reachable from every surface. On the Notes surface the indicator SHALL appear as a status header at the top of the surface; on other surfaces it SHALL remain reachable through a compact indicator in the window toolbar. The indicator SHALL show whether Steno is watching, recording, or needs Accessibility permission, and SHALL show a pulsing state while watching or recording. While recording it SHALL show the active meeting's title and a running elapsed time. The indicator SHALL open a detail view exposing the platform, captured line count, the last saved transcript with Summarize and Reveal actions, and, when permission is missing, a control that opens the macOS Accessibility settings pane. The indicator SHALL NOT offer a manual start control.

#### Scenario: Recording in progress
- **WHEN** a capture session is active
- **THEN** the Notes status header shows a recording state with the meeting title and a running elapsed time, and the detail view shows the platform and captured line count

#### Scenario: Watching with no active meeting
- **WHEN** Steno is watching and no meeting is active
- **THEN** the Notes status header shows a watching state with a pulsing indicator

#### Scenario: Permission missing
- **WHEN** Accessibility permission is not granted
- **THEN** the indicator shows a needs-permission state whose detail view offers a control that opens the macOS Accessibility settings pane

#### Scenario: Status reachable from a non-Notes surface
- **WHEN** the user is on the Settings surface
- **THEN** the window toolbar shows the capture status indicator, and opening it presents the same detail view as the Notes status header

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

### Requirement: Finalize on quit
Steno SHALL finalize any active capture session before the process exits, whether the user quits from the menu bar item, the application menu, or the Dock, so that the transcript sidecar is written, the saved-transcript notification is posted, and the automatic summary is queued exactly as they would be at a normal meeting end.

#### Scenario: Quit during a meeting
- **WHEN** the user quits Steno while a meeting is being captured
- **THEN** the active session is finalized before the process exits, and its transcript carries a sidecar

### Requirement: Saved-transcript handling outlives the main window
The hand-off from a finalized transcript to the summarization pipeline SHALL be wired at the process-lifetime application model, not at a window's view, so that closing the main window while capture continues through the menu bar item does not stop automatic summarization.

#### Scenario: Meeting ends with the main window closed
- **WHEN** the main window is closed, capture continues, and a meeting ends
- **THEN** the finalized transcript is handed to the summarization pipeline exactly as it would be with the window open

