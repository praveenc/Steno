## MODIFIED Requirements

### Requirement: Capture session lifecycle
Steno SHALL begin a capture session when a meeting becomes active and SHALL end it when the meeting ends, the meeting application exits, or a new meeting is detected. A leave-then-rejoin of the same meeting within a configurable grace window SHALL continue the same session rather than starting a new one.

A new meeting SHALL be detected by any of: the meeting identity changing to a different non-empty identifier; the meeting title changing from one non-empty title to a different non-empty title; or, for a platform that exposes an elapsed-since-join timer, that timer resetting, which is inferred when the timer drops by a large amount from a substantial prior value (not on any small decrease, and regardless of the exact new value, since a new meeting's first readable timer value is often tens of seconds to a couple of minutes rather than near zero), so that parse jitter or an early-meeting dip does not split a single meeting while a genuine new join still does. These signals SHALL split two back-to-back meetings into separate transcripts even when the meeting identifier is empty, without splitting a single continuous meeting. A platform that exposes only a title (no stable identifier and no elapsed timer) relies on the title-change signal alone, so two back-to-back meetings that share a title are not split.

For a platform that reports whether its capture process is still running, a meeting SHALL be considered active while that process runs even when the meeting window and captions are momentarily out of reach (for example a popped-out floating video window during a screen share or minimize), held on a longer process-running grace, so that a single meeting is not split when the main meeting window is temporarily unreachable. A platform that does not report a running capture process is held on the ordinary grace window instead.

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

#### Scenario: Back-to-back meetings with empty identifiers split by the connected-time reset
- **WHEN** one meeting ends and another begins within the grace window, both with an empty identifier, and the platform's elapsed-since-join timer drops by a large amount from a substantial prior value on the new join
- **THEN** Steno ends the first session and begins a new one, producing two separate transcripts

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

### Requirement: Meeting identity and title
For an active meeting, Steno SHALL derive a stable meeting identifier and a human-readable display title from the meeting application's Accessibility tree, preferring a meaningful subject over generic user-interface labels. A per-platform fallback label that names only the platform (for example a bare "Webex Meeting") SHALL be treated as a generic label, not a meaningful subject, and SHALL NOT be persisted as the display title.

#### Scenario: Meaningful title available
- **WHEN** the meeting exposes a meaningful subject in its Accessibility tree
- **THEN** Steno records that subject as the display title

#### Scenario: Only a generic label available
- **WHEN** the only title the Accessibility tree exposes is a generic user-interface string
- **THEN** Steno uses a safe default title rather than persisting the generic label

#### Scenario: A platform-only fallback label is treated as generic
- **WHEN** a reader can find no meaningful window title and falls back to a label that names only the platform, such as "Webex Meeting"
- **THEN** Steno uses the safe default title rather than persisting the platform-only label, so the label cannot stand in as a real subject or act as a meeting's only session-split signal
