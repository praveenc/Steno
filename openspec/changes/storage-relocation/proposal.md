## Why
Steno stores its data (transcripts, summaries, and settings) under the macOS Application Support directory (`~/Library/Application Support/Steno`). That path is deep, hidden, and awkward to reach from a terminal. Moving all of Steno's data under a single hidden folder in the user's home directory (`~/.steno`) keeps it in one tidy place that is easy to reach, matches the convention of related tools, and keeps it clearly separate from the app bundle.

## What Changes
- Steno resolves all of its default data paths (transcripts, summaries, capture settings, summarization settings, and onboarding state) under a single per-user base directory, `~/.steno`, instead of `~/Library/Application Support/Steno`.
- A single shared path resolver defines the base directory, so the location is defined once and every store derives from it.
- No in-app migration is added. This is a development-stage default change; existing data is moved by hand.

## Impact
- Affected specs: app-shell (ADDED: per-user data location).
- Affected code: new `StenoPaths` helper; the default resolvers on `TranscriptStore`, `SummaryStore`, `SummarizationSettings`, `CaptureSettings`, and `OnboardingState`.
