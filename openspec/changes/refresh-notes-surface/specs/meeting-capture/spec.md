## MODIFIED Requirements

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
