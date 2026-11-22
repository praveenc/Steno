## MODIFIED Requirements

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

### Requirement: Persistent capture status indicator
Steno SHALL present a capture status capsule in the center of the main window's toolbar on every page. The capsule SHALL show whether Steno is watching, not watching, recording, or needs Accessibility permission, each with a symbol and a text label, and SHALL show a live indicator while watching or recording. While recording it SHALL show the active meeting's title and a running elapsed time. Clicking the capsule SHALL open a detail view exposing the platform and captured line count while recording, a Stop Recording control that ends the session like a natural meeting end, the last saved transcript with Summarize and Reveal actions, and, when permission is missing, an explanation that points to the banner's grant control. The detail view SHALL NOT be a second place that asks for the permission, and the indicator SHALL NOT offer a manual start control.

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
