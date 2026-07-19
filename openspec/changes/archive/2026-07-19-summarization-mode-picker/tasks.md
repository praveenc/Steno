## 1. Proposal and spec

- [x] 1.1 Write proposal, design, and the summarization-settings spec delta
- [x] 1.2 `openspec validate summarization-mode-picker --strict` reports valid

## 2. Mode on the model

- [x] 2.1 Add a `SummarizationMode` enum (off, manual, automatic) with display names
- [x] 2.2 Add a `mode` computed property that maps to and from `enabled` and `automaticOnEnd` and persists

## 3. Settings surface

- [x] 3.1 Replace the two toggles with one picker bound to `mode`
- [x] 3.2 Add helper text that follows the selected mode
- [x] 3.3 No em or en dashes in any UI string

## 4. Tests

- [x] 4.1 Off, Manual, and Automatic map to the expected enablement and automatic-on-end values and persist across a reload

## 5. Validation

- [x] 5.1 `swift build` succeeds with no new package dependency
- [x] 5.2 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` passes, including the new test
- [x] 5.3 `openspec validate summarization-mode-picker --strict` reports valid
- [x] 5.4 Dash-lint the change and any new source (no em or en dashes)
- [x] 5.5 Rebuild the app bundle via `Scripts/bundle.sh`
