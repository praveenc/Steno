# meeting-capture Specification

## Purpose
The meeting-capture capability defines how Steno reads live meeting captions from Zoom, WebEx, and Slack through the macOS Accessibility API and writes them to a transcript file.
It covers the Accessibility permission, platform detection, meeting identity and title, and the session lifecycle that decides when one meeting ends and the next begins.
It also guarantees that capture starts and resumes on its own, that a transcript is finalized on meeting end and on quit, and that the saved transcript reaches summarization even when the main window is closed.

## Requirements

### Requirement: Accessibility authorization
Steno SHALL require the macOS Accessibility permission before capturing, SHALL detect whether it is currently granted, and SHALL guide the user to grant it when it is not. Capture SHALL NOT start until the permission is granted.
The grant control SHALL ask macOS for the permission and, when the permission is still not granted, SHALL also open the macOS Accessibility settings pane, because macOS shows no prompt while an entry for an earlier build of Steno remains in the list.

#### Scenario: Permission not yet granted
- **WHEN** Accessibility permission is not granted
- **THEN** a banner above the meeting list offers a Grant Access control that opens the macOS Accessibility settings pane, and capture does not start

#### Scenario: Grant after a rebuild
- **WHEN** an earlier build of Steno is still listed in Accessibility, so macOS shows no prompt, and the user presses Grant Access
- **THEN** the macOS Accessibility settings pane opens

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
For an active meeting, Steno SHALL derive a stable meeting identifier and a human-readable display title from the meeting application's Accessibility tree, preferring a meaningful subject over generic user-interface labels.
When the application exposes more than one in-meeting window, Steno SHALL prefer a window whose title is a meaningful subject.
A session that began under the safe default title SHALL adopt the first meaningful subject the meeting later exposes, without being split.

#### Scenario: Meaningful title available
- **WHEN** the meeting exposes a meaningful subject in its Accessibility tree
- **THEN** Steno records that subject as the display title

#### Scenario: Only a generic label available
- **WHEN** the only title the Accessibility tree exposes is a generic user-interface string
- **THEN** Steno uses a safe default title rather than persisting the generic label

#### Scenario: The subject window is preferred
- **WHEN** WebEx exposes both a chrome-titled in-meeting window and a window titled with the meeting subject
- **THEN** Steno reads the title, and searches for captions first, in the subject window

#### Scenario: A fallback-titled session adopts the real title
- **WHEN** a session began while only a generic title was available and the meeting later exposes a meaningful subject
- **THEN** the same session continues and its transcript is recorded under that subject

### Requirement: Platform and chrome labels are generic
A per-platform fallback label that names only the platform SHALL be treated as a generic label, not a meaningful subject, and SHALL NOT be persisted as the display title.
A window title that names the meeting application's own chrome rather than the meeting SHALL likewise be treated as generic.
A chrome window title SHALL neither become the display title nor act as a session-split signal when the application moves the meeting between its windows.

#### Scenario: A platform-only fallback label is treated as generic
- **WHEN** a reader can find no meaningful window title and falls back to a label that names only the platform, such as a bare "Webex Meeting"
- **THEN** Steno uses the safe default title rather than persisting the platform-only label, so the label cannot stand in as a real subject or act as a meeting's only session-split signal

#### Scenario: A chrome window title is generic
- **WHEN** the only window title a reader finds names the application's chrome, such as WebEx's "Webex multitasking floating window" or a bare "Webex"
- **THEN** Steno uses the safe default title rather than persisting the chrome title

#### Scenario: The meeting moving between windows does not split it
- **WHEN** a WebEx meeting alternates between its main window, titled with the meeting subject, and its multitasking floating window, while the call continues
- **THEN** Steno keeps one session and one transcript for the whole call

### Requirement: Screen-share view labels are generic
A label that names a screen-share view rather than the meeting SHALL be treated as generic, whether the share tab is selected or not, and including a name Zoom has truncated.
A screen-share view label SHALL neither title a meeting nor split it.

#### Scenario: A screen-share view label is generic
- **WHEN** the only title a reader finds is a Zoom screen-share view label such as "Kyla Wisniewski's screen, selected" or "Rodolfo Rodriguez...'s screen"
- **THEN** Steno uses the safe default title rather than persisting the label

#### Scenario: A screen share does not split the meeting
- **WHEN** a Zoom meeting's title alternates between its topic and a screen-share view label while the call continues
- **THEN** Steno keeps one session and one transcript for the whole call, recorded under the topic

#### Scenario: A capture that begins mid-share adopts the topic
- **WHEN** a Zoom session begins while the only title is a screen-share view label and the meeting later shows its topic
- **THEN** the same session continues and its transcript is recorded under the topic

### Requirement: Live transcript capture
While a meeting is active and Accessibility permission is granted, Steno SHALL read the meeting's live caption or transcript text from the Accessibility tree on a debounced interval and SHALL append only newly appeared text to the current session, without duplicating text already captured.
Meeting-information rows the application shows in the same window SHALL NOT be read as caption text.
Messages in the meeting's chat panel SHALL NOT be read as caption text.

#### Scenario: New caption line appears
- **WHEN** a new line of caption text appears in the meeting application
- **THEN** Steno appends exactly that line to the current session once

#### Scenario: A growing caption revised by recognition is one line
- **WHEN** a speaker's caption grows across reads and a later read re-punctuates, re-cases, or replaces some of the words an earlier read showed (for example "Woman hits yes, there we go, we hit" then "Woman hit 3 yes, there we go. We hit 3. Did we start at 3?"), both reads opening with the same word and the earlier read having at least three words, three quarters of which reappear in order at the start of the later read
- **THEN** Steno keeps one line holding the later read, stamped with the time the first read was captured, and a later, shorter read of that line adds nothing

#### Scenario: Lines with a different opening word stay separate
- **WHEN** a speaker's next caption opens with a different word from the previous one, or either has fewer than three words, or the caption carries no speaker
- **THEN** Steno appends it as its own line, even when the rest of its words match

#### Scenario: Caption element re-read unchanged
- **WHEN** Steno re-reads the caption element and its text has not changed
- **THEN** Steno appends nothing to the current session

#### Scenario: A meeting-information row is not a caption
- **WHEN** the meeting window shows a row such as "Access Code: 24820641177", "Host: ...", or "Meeting number: ..." and no caption text
- **THEN** Steno captures no line from that row

#### Scenario: A chat message is not a caption
- **WHEN** the WebEx meeting window shows a chat message, whether its text reads "pulled into another call" or "Peter M. O’Donnell (AWS): gtg ttys", and no caption text
- **THEN** Steno captures no line from the chat panel

#### Scenario: A WebEx 46.10 chat message is not a caption
- **WHEN** a WebEx chat message cell's description ends "Press Enter to navigate to the action buttons" (WebEx 46.10, 2026-11-20) rather than "Press Enter key to navigate to the action buttons"
- **THEN** Steno captures no line from it

### Requirement: WebEx screen-text caption fallback
When WebEx shows captions with no caption text exposed through Accessibility (WebEx 46.9, recognized by its button-only caption-controls window), Steno SHALL read the captions from the on-screen text of the bottom strip of the meeting window.
Steno SHALL use this screen-text fallback only after the structured Accessibility caption readers have found nothing, and only from that window.

#### Scenario: WebEx captions with no Accessibility text are read from the screen
- **WHEN** WebEx shows its button-only caption-controls window, no structured Accessibility caption reader finds text, and Screen Recording is granted
- **THEN** Steno recognizes the "Name: text" lines in the bottom strip of the meeting window and appends them to the session, collapsing a line that grows across reads into one line, including when the speaker's name is truncated differently between reads

### Requirement: No free-form captions beside the WebEx caption controls
While the WebEx caption-controls window is present, Steno SHALL NOT read free-form "Name: text" values from the Accessibility tree as captions.

#### Scenario: A free-form value is not a caption
- **WHEN** the caption-controls window is present and the Accessibility tree holds a free-form "Name: text" value
- **THEN** Steno captures no line from that value

### Requirement: Screen-text fallback permission
The screen-text fallback SHALL read only with the macOS Screen Recording permission, which Steno SHALL request at most once per launch.
Without that permission Steno SHALL capture nothing from that window and SHALL otherwise behave as if the fallback did not exist.

#### Scenario: The screen-text fallback without Screen Recording
- **WHEN** the caption-controls window is present and Screen Recording is not granted
- **THEN** Steno asks for the permission at most once per launch and captures nothing, not even a chat notification

### Requirement: Screen-text fallback state and pacing
The screen-text fallback SHALL keep its speaker spellings and its last result per meeting.
The screen-text fallback SHALL NOT add to a meeting text it read before that meeting began.
The screen-text fallback SHALL read the strip on every poll while no earlier read is still running, with at most one read running at a time.

#### Scenario: One speaker keeps one name across screen-text misreads
- **WHEN** screen-text reads of one person's growing caption spell the truncated name differently, for example "Ben Schiborr(He...", "Ben Schiborr (He..", or with a Cyrillic "Н" for "H"
- **THEN** Steno files every read under the first spelling it saw for that person in the current meeting, so the caption still collapses into one line

#### Scenario: Screen-text state does not carry into the next meeting
- **WHEN** a WebEx meeting read through the screen-text fallback ends and another meeting begins within seconds
- **THEN** the new meeting's speakers are named from the spellings read in the new meeting only, and no line read during the earlier meeting, including one from a screen read still running when the new meeting began, is added to the new meeting

#### Scenario: The screen-text fallback reads on every poll
- **WHEN** the screen-text fallback is in use and polls arrive about every 1.5 seconds, each up to 0.2 seconds early or late, and each read finishes before the next poll
- **THEN** every poll starts a screen read, and no two reads run at once

### Requirement: Bounded Accessibility reads per poll
Each poll SHALL read each Accessibility value of the meeting application at most once.
A poll SHALL NOT read beneath the application's menu bars except for a diagnostic dump.
A poll SHALL NOT descend into an element listed as its own child or window.

#### Scenario: A poll reads each value once
- **WHEN** the readers of one poll walk the same meeting application tree several times
- **THEN** each attribute, child list, and window list of each element is read from the application at most once, and every reader returns what it would have returned reading the tree directly

#### Scenario: Menu bars are not read for capture
- **WHEN** a poll reads a meeting application with menu bars
- **THEN** no element beneath a menu bar is read for capture, while a diagnostic dump of the same application still records its menu items

#### Scenario: A locked screen does not multiply the walk
- **WHEN** the screen is locked and the meeting application's root lists itself as a child and as its only window
- **THEN** the readers walk the root once and the poll costs what it costs unlocked

### Requirement: Capture session lifecycle
Steno SHALL begin a capture session when a meeting becomes active and SHALL end it when the meeting ends, the meeting application exits, or a new meeting is detected.
A leave-then-rejoin of the same meeting within a configurable grace window SHALL continue the same session rather than starting a new one.

#### Scenario: Meeting ends
- **WHEN** an active meeting ends or its application exits
- **THEN** Steno ends the session and finalizes its transcript file

#### Scenario: Brief leave and rejoin
- **WHEN** the user leaves the meeting and rejoins the same meeting within the grace window
- **THEN** Steno continues capturing into the same session and the same file

### Requirement: New meeting detection
A new meeting SHALL be detected by any of: the meeting platform changing; the meeting identity changing to a different non-empty identifier; the meeting title changing from one non-empty title to a different non-empty title; or, for a platform that exposes an elapsed-since-join timer, that timer resetting.
These signals SHALL split two back-to-back meetings into separate transcripts even when the meeting identifier is empty, without splitting a single continuous meeting.

#### Scenario: A different meeting starts
- **WHEN** a meeting with a different non-empty identifier becomes active
- **THEN** Steno ends the previous session and begins a new one

#### Scenario: A meeting on a different platform starts
- **WHEN** an active session's platform is one meeting application and the next observation comes from a different meeting application, even with an empty identifier and the same or a generic title
- **THEN** Steno ends the previous session and begins a new one, so the second platform's captions never land in the first platform's transcript

#### Scenario: Back-to-back meetings split by a title change
- **WHEN** the active meeting's non-empty title changes to a different non-empty title
- **THEN** Steno ends the previous session and begins a new one

#### Scenario: A title-only platform does not split two same-titled meetings
- **WHEN** a platform that exposes only a title (no stable identifier and no elapsed timer) runs two back-to-back meetings that carry the same non-empty title, within the grace window
- **THEN** Steno cannot detect a new meeting from the title alone and continues one session, because that platform relies on the title-change signal alone

### Requirement: Elapsed timer reset detection
A reset of the elapsed-since-join timer SHALL be inferred when the timer drops by at least a threshold amount (60 seconds) from a substantial prior value.
A smaller decrease SHALL NOT be inferred as a reset.
The inference SHALL hold regardless of the exact new value, since a new meeting's first readable timer value is often tens of seconds to a couple of minutes rather than near zero.
Parse jitter or an early-meeting dip SHALL NOT split a single meeting, while a genuine new join still does.

#### Scenario: Back-to-back meetings with empty identifiers split by the connected-time reset
- **WHEN** one meeting ends and another begins within the grace window, both with an empty identifier, and the platform's elapsed-since-join timer drops by a large amount from a substantial prior value on the new join
- **THEN** Steno ends the first session and begins a new one, producing two separate transcripts

#### Scenario: A drop of exactly the threshold splits
- **WHEN** the elapsed-since-join timer drops by exactly the threshold amount from a substantial prior value
- **THEN** Steno treats it as a new join and splits, while a drop one second smaller does not

#### Scenario: A back-to-back join whose first readable timer value is not near zero still splits
- **WHEN** the new meeting's first readable elapsed-since-join value is tens of seconds to a couple of minutes (because of join latency, timer render delay, or a screen share hiding the timer), following a substantial prior value
- **THEN** Steno detects the large drop and splits the transcript

#### Scenario: A single meeting is not split by normal timer advancement
- **WHEN** an active meeting continues and its elapsed-since-join timer increases across polls
- **THEN** Steno continues the same session and does not split the transcript

#### Scenario: A mid-meeting reconnect does not split the session
- **WHEN** the meeting reconnects mid-session and the elapsed-since-join timer keeps counting from the original join rather than dropping
- **THEN** Steno continues the same session and does not split the transcript

### Requirement: Process-running grace
For a platform that reports whether its capture process is still running, a meeting SHALL be considered active while that platform's own process runs, even when the meeting window and captions are momentarily out of reach, held on a longer process-running grace.
This SHALL keep a single meeting from splitting while its main meeting window is temporarily unreachable.
A platform that does not report a running capture process SHALL be held on the ordinary grace window instead.

#### Scenario: A meeting stays active while the video is floating during a screen share
- **WHEN** the platform reports its capture process is still running while the meeting video pops out to a floating window during a screen share or minimize, so the main meeting window and captions are out of reach
- **THEN** Steno keeps the session active and does not split the transcript, resuming caption capture when the full window returns

### Requirement: Process-running grace limits
Only the process of the platform that produced the active session SHALL hold it; another platform's idle application SHALL NOT keep a finished session open.
The process-running grace SHALL be at least as long as the configured ordinary grace window, so a screen share can never end a meeting sooner than a closed application would.

#### Scenario: Another platform's idle application does not hold a finished session
- **WHEN** a session on a platform that does not report a running process (or whose process has exited) loses its meeting, while a different platform's application is open with no meeting
- **THEN** Steno holds the session only for the ordinary grace window, not the process-running grace, and ends it when that window passes

#### Scenario: The process grace never undercuts the configured grace
- **WHEN** the user has set the ordinary grace window longer than the built-in process-running grace and a meeting's window becomes unreachable while its process runs
- **THEN** Steno holds the session for at least the configured grace window

### Requirement: Transcript file output
Each capture session SHALL be written to a single plain-text file in a dedicated capture directory, named with the platform, the meeting identifier, and the session start timestamp, so a later processing stage can find and consume it.

#### Scenario: Session start creates one file
- **WHEN** a capture session begins
- **THEN** Steno creates exactly one transcript file named for the platform, meeting identifier, and session start time

#### Scenario: Lines append in order
- **WHEN** the session is active and new transcript text is captured
- **THEN** Steno appends that text to the session's single file in the order it was captured

### Requirement: Atomic transcript updates
Updates to the transcript file SHALL be atomic: the file path SHALL always resolve to a complete transcript, either the previous full state or the new full state.
The transcript file SHALL NOT be observable in a partially written state, so an interrupted write never corrupts the transcript.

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
The leave and rejoin grace window SHALL default to 15 seconds and SHALL be configurable by the user from Settings within a bounded range of 15 to 180 seconds, in 15 second steps.
A change to the grace window SHALL apply to the running capture without requiring a relaunch and SHALL persist across launches.

#### Scenario: Default grace window
- **WHEN** Steno runs without a stored grace window preference
- **THEN** it uses a 15 second leave and rejoin grace window

#### Scenario: User changes the grace window
- **WHEN** the user sets a new grace window value in Settings
- **THEN** the running capture uses the new value and the value persists to the next launch

#### Scenario: Grace window stays in range
- **WHEN** a stored or entered grace window value falls outside 15 to 180 seconds or between steps
- **THEN** Steno rounds it to the nearest 15 second step and clamps it into that range

#### Scenario: The wait steps down to 15 seconds
- **WHEN** the user presses the Settings stepper's down arrow from any value
- **THEN** the wait moves down in 15 second steps and stops at 15 seconds

### Requirement: Grace window settings normalization
A stored value written before the 15 second floor existed that equals the old 30 second floor SHALL load as 15 seconds, once.
Whenever loading changes a stored value (that move, clamping, or rounding to a step), Steno SHALL write the settings file at launch, so the file always says what Steno uses.
A settings file that already matches, or one that does not exist, SHALL NOT be written.

#### Scenario: The old floor moves to the new one
- **WHEN** Steno loads a settings file written before this change that stores a 30 second wait
- **THEN** it uses 15 seconds, and a 30 second wait the user chooses afterwards is kept

#### Scenario: The file says what Steno uses
- **WHEN** Steno launches with a settings file whose wait loads as a different value (an old 30, an out-of-range value, or one between steps)
- **THEN** the file holds the value Settings shows and the engine uses before the user changes anything

### Requirement: Automatic watching and resume
Steno SHALL watch for meetings without a manual start control.
When Accessibility permission is granted and automatic watching is enabled, Steno SHALL be watching.
When permission is not granted at launch, Steno SHALL resume watching automatically once permission transitions to granted, without a relaunch and without a manual action.

#### Scenario: Permission granted after launch
- **WHEN** Steno launched without Accessibility permission and the user later grants it
- **THEN** Steno resumes watching automatically without the user starting capture manually

### Requirement: Toggling automatic watching while running
Enabling the automatic-watching setting while the app is running SHALL start watching.
Disabling it SHALL stop watching and SHALL finalize any active capture session, so the status never reports a recording while nothing is being watched and a later start never continues a stale transcript.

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
Steno SHALL present a capture status capsule in the center of the main window's toolbar on every page.
The capsule SHALL show whether Steno is watching, not watching, recording, recording a meeting that has no captions, or needs Accessibility permission, each with a symbol and a text label.
The capsule SHALL show a live indicator while watching or recording.
While recording it SHALL show the active meeting's title and a running elapsed time.

#### Scenario: Recording in progress
- **WHEN** a capture session is active
- **THEN** the toolbar capsule shows a recording state with the meeting title and a running elapsed time, and its detail view shows the platform, the captured line count, and Stop Recording

#### Scenario: Watching with no active meeting
- **WHEN** Steno is watching and no meeting is active
- **THEN** the toolbar capsule shows a watching state with a live indicator

#### Scenario: Status reachable from a non-Notes surface
- **WHEN** the user is on the Settings page
- **THEN** the toolbar shows the same capture status capsule, and opening it presents the same detail view as on the Notes surface

### Requirement: Capture status detail view
Clicking the capsule SHALL open a detail view exposing the platform and captured line count while recording, a Stop Recording control that ends the session like a natural meeting end, the last saved transcript with Summarize and Reveal actions, and, when permission is missing, an explanation that points to the banner's grant control.
The detail view SHALL NOT be a second place that asks for the permission, and the indicator SHALL NOT offer a manual start control.

#### Scenario: Permission missing
- **WHEN** Accessibility permission is not granted
- **THEN** the capsule shows a needs-permission state, and its detail view explains the permission and points to the banner above the meeting list rather than offering its own grant control

### Requirement: No captions warning
When a meeting has been live for 15 seconds without a single caption line, the capsule SHALL show a No captions state naming the platform whose captions to turn on.
Steno SHALL post one notification for that meeting.
The No captions state SHALL clear when a caption arrives and SHALL reset for the next meeting.

#### Scenario: A meeting with captions off says so
- **WHEN** a Slack huddle, Zoom meeting, or WebEx call has been live for 15 seconds and no caption line has been read
- **THEN** the capsule shows No captions with the platform to turn captions on in, and one notification says the same

#### Scenario: Captions turned on clear the warning
- **WHEN** the first caption line arrives in a meeting showing No captions
- **THEN** the capsule shows the recording state, and no further notification is posted for that meeting

### Requirement: Stable live indicator
The live indicator's halo SHALL be drawn from the clock around a dot that never moves.
The halo SHALL stay inside the capsule, including as the capsule first appears.

#### Scenario: The watching dot stays in place
- **WHEN** the main window opens and the capsule shows Watching for meetings
- **THEN** the dot appears in its place inside the capsule and only its halo pulses

### Requirement: Deterministic caption extraction contract
The per-platform Accessibility readers SHALL derive their captions, meeting-active signal, title, meeting identifier, and (where the platform exposes one) elapsed-since-join timer as a deterministic function of the Accessibility node tree they are given, independent of any live process.
Each reader SHALL be exercisable against an in-memory node tree so its output for a known meeting UI layout is verifiable without a running meeting.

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

### Requirement: Reader seam preserves runtime capture
Refactoring the readers to read through the node-tree seam SHALL NOT change what is captured at runtime.

#### Scenario: Live capture through the seam
- **WHEN** a reader reads a live meeting application through the node-tree seam
- **THEN** it captures the same captions, title, identifier, and elapsed time it captured before reading through the seam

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

### Requirement: Screen Recording status in Settings
The Settings surface SHALL show whether Steno has the macOS Screen Recording permission, which the WebEx screen-text caption reader needs, and SHALL offer a control that opens the Screen Recording pane of System Settings when it is not granted, so a permission dropped by a rebuild is visible before a meeting rather than after it.

#### Scenario: Screen Recording granted
- **WHEN** Steno has the Screen Recording permission
- **THEN** Settings shows it as granted with no action

#### Scenario: Screen Recording not granted
- **WHEN** Steno does not have the Screen Recording permission
- **THEN** Settings says WebEx captions need it and offers a control that opens the Screen Recording pane of System Settings

### Requirement: Stop Recording ignores the stopped meeting
When the user chooses Stop Recording, Steno SHALL end the capture session and finalize its transcript as a natural meeting end does. While that same meeting stays active, Steno SHALL NOT begin a new capture session or transcript for it. Every Stop Recording control (the capture detail view and the menu bar panel) SHALL behave the same. Turning automatic watching off SHALL NOT start this ignore.

#### Scenario: Stop during a live meeting starts no new transcript
- **WHEN** a meeting is being recorded, the user chooses Stop Recording, and the same meeting stays active on later polls
- **THEN** Steno finalizes the transcript once and begins no new session or transcript for that meeting

#### Scenario: Stop from the menu bar behaves the same
- **WHEN** the user chooses Stop Recording in the menu bar panel while the meeting is still live
- **THEN** Steno ends the transcript and ignores that meeting until it ends, as Stop Recording in the capture detail view does

#### Scenario: Turning watching off does not ignore the meeting
- **WHEN** the user turns automatic watching off during a meeting and turns it back on while the same meeting is still live
- **THEN** Steno begins a fresh capture session for that meeting

### Requirement: The ignore after Stop ends with the meeting
The ignore that Stop Recording starts SHALL end when the stopped meeting ends or a different meeting starts. The stopped meeting ends when it is no longer detected past the grace window that holds a live session (the ordinary grace window, or the process-running grace while its platform's process runs). A different meeting is one detected by the signals that split two back-to-back meetings; it SHALL begin a new capture session at once.

#### Scenario: The stopped meeting ending clears the ignore
- **WHEN** the user stopped a live meeting, that meeting is then no longer detected past the grace window, and a meeting later becomes active
- **THEN** Steno begins a new capture session for that meeting

#### Scenario: A different meeting after Stop records
- **WHEN** the user stopped a live meeting and a different meeting is then detected (a different platform, a different non-empty identifier, a different non-empty title, or a connected-time reset)
- **THEN** Steno begins a new capture session for the different meeting at once
