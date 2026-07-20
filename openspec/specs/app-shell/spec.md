# app-shell Specification

## Purpose
The app-shell capability defines how Steno launches and how the user moves between its top-level surfaces. It guarantees a single-process macOS app that opens one main window and presents exactly three navigable surfaces (Record, Notes, and Settings), giving every later feature a stable, testable place to live.
## Requirements
### Requirement: Single-process app launch
Steno SHALL launch as a single-process macOS application that presents one main window on startup, with no separate background service or helper process.

#### Scenario: Cold launch shows the main window
- **WHEN** the user launches Steno for the first time
- **THEN** a single main window appears with the Notes surface selected by default

### Requirement: Primary navigation surfaces
The app SHALL present exactly two navigable surfaces (Notes and Settings) from the main window, and the user SHALL be able to switch between them.

#### Scenario: Navigate to the Notes surface
- **WHEN** the user selects Notes from the navigation sidebar
- **THEN** the main content area displays the Notes surface

#### Scenario: Navigate to the Settings surface
- **WHEN** the user selects Settings from the navigation sidebar
- **THEN** the main content area displays the Settings surface

### Requirement: Labeled placeholder content
Each surface SHALL render an identifiable, labeled placeholder until its own feature change replaces it, so that the shell is verifiable before any feature logic exists.

#### Scenario: Each surface shows its placeholder
- **WHEN** the user views any surface on a fresh build
- **THEN** that surface displays a placeholder labeled with the surface name

### Requirement: Per-user data location
Steno SHALL store all of its persistent data (meeting transcripts, summaries, capture settings, summarization settings, and onboarding state) under a single per-user base directory in the user's home folder (`~/.steno`), rather than in the macOS Application Support directory or inside the app bundle, so the data stays in one place that is easy to reach and is untouched by reinstalling the app.

#### Scenario: Default data paths resolve under the home base directory
- **WHEN** Steno resolves any default data path (transcripts, summaries, or a settings file)
- **THEN** that path is located under the `~/.steno` base directory in the user's home folder

#### Scenario: Data survives replacing the app bundle
- **WHEN** the app bundle is removed or replaced
- **THEN** the user's transcripts, summaries, and settings under `~/.steno` are unaffected

