## Why

On 2026-12-04 the one-time move of a stored 30 second wait to 15 ran only in memory: Settings showed 15 and capture used 15, while `~/.steno/capture-settings.json` still said 30, because Steno wrote the file only when a setting changed.
Settings apply and save as soon as they change, with no Save button, so the file is the only lasting record; it must not disagree with what the app shows.
The summarization settings had the same gap: a previous default model was bumped to the current one in memory only.

## What Changes

- At launch, when loading a settings file changes any value, Steno writes the file back at once: capture settings (the old 30, clamping, rounding to a step) and summarization settings (the default-model bump).
- A file that already matches, and a missing file, are not written.
- A summarization settings file that does not decode is left as it is (loading it turns summarization off and keeps it for inspection).
- No new UI: settings still apply and save the moment they change, as Mac settings do.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: Configurable grace window writes a value changed on load back to the file.
- `summarization-settings`: Summarization controls write a value changed on load back to the file, and keep a damaged file.

## Impact

- `Sources/StenoCore/Capture/CaptureSettingsModel.swift`, `CaptureSettings.swift`: write back on load; `encoded()`.
- `Sources/StenoCore/Summarize/SummarizationSettingsModel.swift`, `SummarizationSettings.swift`: the same.
- Tests in `CaptureSettingsTests.swift` and `SummarizationSettingsModelTests.swift`.
