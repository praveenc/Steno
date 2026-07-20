## ADDED Requirements
### Requirement: Per-user data location
Steno SHALL store all of its persistent data (meeting transcripts, summaries, capture settings, summarization settings, and onboarding state) under a single per-user base directory in the user's home folder (`~/.steno`), rather than in the macOS Application Support directory or inside the app bundle, so the data stays in one place that is easy to reach and is untouched by reinstalling the app.

#### Scenario: Default data paths resolve under the home base directory
- **WHEN** Steno resolves any default data path (transcripts, summaries, or a settings file)
- **THEN** that path is located under the `~/.steno` base directory in the user's home folder

#### Scenario: Data survives replacing the app bundle
- **WHEN** the app bundle is removed or replaced
- **THEN** the user's transcripts, summaries, and settings under `~/.steno` are unaffected
