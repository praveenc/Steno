# app-shell Specification

## Purpose
The app-shell capability defines how Steno launches and how the user moves between its top-level surfaces. It guarantees a single-process macOS app that opens one main window and presents exactly three navigable surfaces (Record, Notes, and Settings), giving every later feature a stable, testable place to live.
## Requirements
### Requirement: Single-process app launch
Steno SHALL launch as a single-process macOS application that presents one main window on startup, with no separate background service or helper process.

#### Scenario: Cold launch shows the main window
- **WHEN** the user launches Steno for the first time
- **THEN** a single main window appears with the Record surface selected by default

### Requirement: Primary navigation surfaces
The app SHALL present exactly three navigable surfaces (Record, Notes, and Settings) from the main window, and the user SHALL be able to switch between them.

#### Scenario: Navigate to the Notes surface
- **WHEN** the user selects Notes from the navigation sidebar
- **THEN** the main content area displays the Notes surface

#### Scenario: Navigate to the Settings surface
- **WHEN** the user selects Settings from the navigation sidebar
- **THEN** the main content area displays the Settings surface

### Requirement: Labeled placeholder content
Each surface SHALL render an identifiable, labeled placeholder until its own feature change replaces it, so that the shell is verifiable before any feature logic exists.

#### Scenario: Each surface shows its placeholder
- **WHEN** the user views any of the three surfaces on a fresh build
- **THEN** that surface displays a placeholder labeled with the surface name

