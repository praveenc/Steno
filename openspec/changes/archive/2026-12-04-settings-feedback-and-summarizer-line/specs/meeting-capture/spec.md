## MODIFIED Requirements

### Requirement: Persistent capture status indicator
Steno SHALL present a capture status capsule in the center of the main window's toolbar on every page. The capsule SHALL show whether Steno is watching, not watching, recording, recording a meeting that has no captions, or needs Accessibility permission, each with a symbol and a text label, and SHALL show a live indicator while watching or recording. The live indicator's halo SHALL be drawn from the clock around a dot that never moves and SHALL stay inside the capsule, including as the capsule first appears. While recording it SHALL show the active meeting's title and a running elapsed time. Clicking the capsule SHALL open a detail view exposing the platform and captured line count while recording, a Stop Recording control that ends the session like a natural meeting end, the last saved transcript with Summarize and Reveal actions, and, when permission is missing, an explanation that points to the banner's grant control. The detail view SHALL NOT be a second place that asks for the permission, and the indicator SHALL NOT offer a manual start control. When a meeting has been live for 15 seconds without a single caption line, the capsule SHALL show a No captions state naming the platform whose captions to turn on, and Steno SHALL post one notification for that meeting; the state SHALL clear when a caption arrives and SHALL reset for the next meeting.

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

#### Scenario: The watching dot stays in place
- **WHEN** the main window opens and the capsule shows Watching for meetings
- **THEN** the dot appears in its place inside the capsule and only its halo pulses
