## MODIFIED Requirements

### Requirement: Configurable grace window
The leave and rejoin grace window SHALL default to 15 seconds and SHALL be configurable by the user from Settings within a bounded range of 15 to 180 seconds, in 15 second steps. A change to the grace window SHALL apply to the running capture without requiring a relaunch and SHALL persist across launches. A stored value written before the 15 second floor existed that equals the old 30 second floor SHALL load as 15 seconds, once.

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

#### Scenario: The old floor moves to the new one
- **WHEN** Steno loads a settings file written before this change that stores a 30 second wait
- **THEN** it uses 15 seconds, and a 30 second wait the user chooses afterwards is kept

### Requirement: Persistent capture status indicator
Steno SHALL present a capture status capsule in the center of the main window's toolbar on every page. The capsule SHALL show whether Steno is watching, not watching, recording, recording a meeting that has no captions, or needs Accessibility permission, each with a symbol and a text label, and SHALL show a live indicator while watching or recording. While recording it SHALL show the active meeting's title and a running elapsed time. Clicking the capsule SHALL open a detail view exposing the platform and captured line count while recording, a Stop Recording control that ends the session like a natural meeting end, the last saved transcript with Summarize and Reveal actions, and, when permission is missing, an explanation that points to the banner's grant control. The detail view SHALL NOT be a second place that asks for the permission, and the indicator SHALL NOT offer a manual start control. When a meeting has been live for 15 seconds without a single caption line, the capsule SHALL show a No captions state naming the platform whose captions to turn on, and Steno SHALL post one notification for that meeting; the state SHALL clear when a caption arrives and SHALL reset for the next meeting.

#### Scenario: Recording in progress
- **WHEN** a capture session is active
- **THEN** the toolbar capsule shows a recording state with the meeting title and a running elapsed time, and its detail view shows the platform, the captured line count, and Stop Recording

#### Scenario: Watching with no active meeting
- **WHEN** Steno is watching and no meeting is active
- **THEN** the toolbar capsule shows a watching state with a live indicator

#### Scenario: Permission missing
- **WHEN** Accessibility permission is not granted
- **THEN** the capsule shows a needs-permission state, and its detail view explains the permission and points to the banner above the meeting list rather than offering its own grant control

#### Scenario: Status reachable from a non-Notes surface
- **WHEN** the user is on the Settings page
- **THEN** the toolbar shows the same capture status capsule, and opening it presents the same detail view as on the Notes surface

#### Scenario: A meeting with captions off says so
- **WHEN** a Slack huddle, Zoom meeting, or WebEx call has been live for 15 seconds and no caption line has been read
- **THEN** the capsule shows No captions with the platform to turn captions on in, and one notification says the same

#### Scenario: Captions turned on clear the warning
- **WHEN** the first caption line arrives in a meeting showing No captions
- **THEN** the capsule shows the recording state, and no further notification is posted for that meeting
