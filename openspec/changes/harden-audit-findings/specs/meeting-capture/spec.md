## MODIFIED Requirements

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

## ADDED Requirements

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
