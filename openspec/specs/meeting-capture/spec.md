# meeting-capture Specification

## Purpose
TBD - created by archiving change capture-meetings. Update Purpose after archive.
## Requirements
### Requirement: Accessibility authorization
Steno SHALL require the macOS Accessibility permission before capturing, SHALL detect whether it is currently granted, and SHALL guide the user to grant it when it is not. Capture SHALL NOT start until the permission is granted.

#### Scenario: Permission not yet granted
- **WHEN** the user opens the Record surface and Accessibility permission is not granted
- **THEN** Steno shows an explanation and a control that opens the macOS Accessibility settings pane, and capture does not start

#### Scenario: Permission granted
- **WHEN** Accessibility permission is granted
- **THEN** Steno enables capture and the Record surface presents its capture controls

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

#### Scenario: Meaningful title available
- **WHEN** the meeting exposes a meaningful subject in its Accessibility tree
- **THEN** Steno records that subject as the display title

#### Scenario: Only a generic label available
- **WHEN** the only title the Accessibility tree exposes is a generic user-interface string
- **THEN** Steno uses a safe default title rather than persisting the generic label

### Requirement: Live transcript capture
While a meeting is active and Accessibility permission is granted, Steno SHALL read the meeting's live caption or transcript text from the Accessibility tree on a debounced interval and SHALL append only newly appeared text to the current session, without duplicating text already captured.

#### Scenario: New caption line appears
- **WHEN** a new line of caption text appears in the meeting application
- **THEN** Steno appends exactly that line to the current session once

#### Scenario: Caption element re-read unchanged
- **WHEN** Steno re-reads the caption element and its text has not changed
- **THEN** Steno appends nothing to the current session

### Requirement: Capture session lifecycle
Steno SHALL begin a capture session when a meeting becomes active and SHALL end it when the meeting ends, the meeting application exits, or the meeting identity changes to a different non-empty identifier. A leave-then-rejoin of the same meeting within a configurable grace window SHALL continue the same session rather than starting a new one.

#### Scenario: Meeting ends
- **WHEN** an active meeting ends or its application exits
- **THEN** Steno ends the session and finalizes its transcript file

#### Scenario: Brief leave and rejoin
- **WHEN** the user leaves the meeting and rejoins the same meeting within the grace window
- **THEN** Steno continues capturing into the same session and the same file

#### Scenario: A different meeting starts
- **WHEN** a meeting with a different non-empty identifier becomes active
- **THEN** Steno ends the previous session and begins a new one

### Requirement: Transcript file output
Each capture session SHALL be written to a single plain-text file in a dedicated capture directory, named with the platform, the meeting identifier, and the session start timestamp, so a later processing stage can find and consume it.

#### Scenario: Session start creates one file
- **WHEN** a capture session begins
- **THEN** Steno creates exactly one transcript file named for the platform, meeting identifier, and session start time

#### Scenario: Lines append in order
- **WHEN** the session is active and new transcript text is captured
- **THEN** Steno appends that text to the session's single file in the order it was captured

### Requirement: Record surface capture status
The Record surface SHALL show the current Accessibility permission state, whether capture is idle or active, the active meeting's title and platform, the elapsed capture time, and a control to stop capture manually.

#### Scenario: Capture active
- **WHEN** a capture session is active
- **THEN** the Record surface shows the meeting title, the platform, a running elapsed timer, and a Stop control

#### Scenario: User stops capture
- **WHEN** the user activates the Stop control during an active session
- **THEN** Steno ends the session and the Record surface returns to its idle state

