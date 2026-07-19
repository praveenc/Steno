## ADDED Requirements

### Requirement: Automatic watching and resume
Steno SHALL watch for meetings without a manual start control. When Accessibility permission is granted and automatic watching is enabled, Steno SHALL be watching. When permission is not granted at launch, Steno SHALL resume watching automatically once permission transitions to granted, without a relaunch and without a manual action. Enabling the automatic-watching setting while the app is running SHALL start watching, and disabling it SHALL stop watching.

#### Scenario: Permission granted after launch
- **WHEN** Steno launched without Accessibility permission and the user later grants it
- **THEN** Steno resumes watching automatically without the user starting capture manually

#### Scenario: Enabling watching while running
- **WHEN** automatic watching is off and the user turns it on in Settings
- **THEN** Steno starts watching immediately, provided permission is granted

#### Scenario: Disabling watching while running
- **WHEN** watching is active and the user turns automatic watching off in Settings
- **THEN** Steno stops watching

### Requirement: Persistent capture status indicator
Steno SHALL present a capture status indicator that is visible from every surface, pinned to the sidebar. The indicator SHALL show whether Steno is watching, recording, or needs Accessibility permission. While recording it SHALL show the active meeting's title and a running elapsed time. The indicator SHALL open a detail view exposing the platform, captured line count, the last saved transcript with Summarize and Reveal actions, and, when permission is missing, a control that opens the macOS Accessibility settings pane. The indicator SHALL NOT offer a manual start or stop control.

#### Scenario: Recording in progress
- **WHEN** a capture session is active
- **THEN** the indicator shows a recording state with the meeting title and a running elapsed time, and its detail view shows the platform and captured line count

#### Scenario: Watching with no active meeting
- **WHEN** Steno is watching and no meeting is active
- **THEN** the indicator shows a watching state

#### Scenario: Permission missing
- **WHEN** Accessibility permission is not granted
- **THEN** the indicator shows a needs-permission state whose detail view offers a control that opens the macOS Accessibility settings pane

## MODIFIED Requirements

### Requirement: Accessibility authorization
Steno SHALL require the macOS Accessibility permission before capturing, SHALL detect whether it is currently granted, and SHALL guide the user to grant it when it is not. Capture SHALL NOT start until the permission is granted.

#### Scenario: Permission not yet granted
- **WHEN** Accessibility permission is not granted
- **THEN** the capture status indicator shows a grant affordance that opens the macOS Accessibility settings pane, and capture does not start

#### Scenario: Permission granted
- **WHEN** Accessibility permission is granted
- **THEN** Steno enables capture and begins watching automatically

## REMOVED Requirements

### Requirement: Record surface capture status
**Reason**: The Record surface is removed. Capture status now lives in an always-visible sidebar indicator described by the new "Persistent capture status indicator" behavior, and there is no manual stop control.
**Migration**: Read capture status from the sidebar indicator and its popover on any surface. The meeting title, platform, elapsed time, captured line count, and last saved transcript actions are shown in the popover.
