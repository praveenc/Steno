## ADDED Requirements

### Requirement: Automatic capture on launch
Steno SHALL begin watching for meetings automatically when it launches, without requiring the user to start capture manually, provided Accessibility permission is granted. Watching SHALL persist for the running app regardless of which surface is shown and SHALL NOT stop when the user navigates away from the Record surface. When Accessibility permission is not granted at launch, Steno SHALL remain in the needs-permission state and SHALL NOT start capturing. A setting SHALL let the user disable automatic watching on launch; it SHALL default to enabled.

#### Scenario: Watching starts on launch
- **WHEN** Steno launches with Accessibility permission granted and automatic watching enabled
- **THEN** Steno begins watching for meetings without the user starting capture manually

#### Scenario: Permission not granted at launch
- **WHEN** Steno launches and Accessibility permission is not granted
- **THEN** Steno stays in the needs-permission state and does not start watching

#### Scenario: Automatic watching disabled
- **WHEN** Steno launches with automatic watching disabled
- **THEN** Steno does not start watching on launch and the manual start control remains available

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
