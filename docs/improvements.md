# Steno: codebase audit findings

Date: 2026-11-21.
Baseline: `main` at `102e228`, build warning-free, 445 tests in 69 suites pass, no active OpenSpec change.
Method: every file under `Sources/`, `Tests/`, `openspec/specs/`, `Scripts/`, and the root docs was read.
A symbol scan found every declaration with no reference outside its own file or outside the tests.
The build was run with `-Xswiftc -warnings-as-errors` and produced no diagnostics.

Not found: compiler warnings, em or en dashes, TODO markers, non-atomic transcript writes, unused imports.

Status column: `open`, `done`, or `dropped` (with the reason).

## Group A: fix now

These items change no behavior and need no OpenSpec change.
Apply them without asking.

| # | Location | Problem | Action | Status |
|---|---|---|---|---|
| A1 | `Sources/StenoCore/Summarize/NotesBrowserModel.swift`, `makeDefault()` | No caller. | Delete. | done 46096ea |
| A2 | `Sources/StenoCore/Capture/CaptureEngine.swift`, `openSettings()` | No caller. `requestPermission()` calls the authorizer directly. | Delete. | done 46096ea |
| A3 | `Sources/StenoCore/Summarize/SummarizationCoordinator.swift`, `hasSummary(forTranscript:)` | No caller. Tests call `SummaryStore.hasSummary` directly. | Delete. | done 46096ea |
| A4 | `Sources/StenoCore/Summarize/SummarizationSettings.swift`, `regionFromBedrockHost` | Duplicate of `BedrockRuntimeProvider.region(fromHost:)`. No test covers it. | Delete. Call `BedrockRuntimeProvider.region(fromHost:)` from `normalized()`. | done 46096ea |
| A5 | `Sources/StenoCore/Summarize/NotesBrowserModel.swift`, `NoteTimeWindow.label` | Only `NotesWeekGroupingTests.timeWindowLabelsAndOrder` reads it. Production reads `libraryTitle` in `RootView.swift`. The two strings differ ("All" and "All Meetings"). The doc comment names a picker that no longer exists. | Delete `label` and the test. | done ad77d62 |
| A6 | `Sources/StenoCore/Summarize/SummarizationSettingsModel.swift`, `isEnabled` and `isAutomaticOnEnd` | Only `SummarizationSettingsModelTests.togglesPersist` uses them. `mode` replaced them. | Delete both. Rewrite the test to set `mode`. | done ad77d62 |
| A7 | `Sources/StenoCore/Summarize/SummarizationCoordinator.swift`, `noteURL(forTranscript:)` | Only `NotesBrowserModelTests` line 126 uses it. | Delete. Point the test at `SummaryStore(directory:).noteURL(forTranscript:)`. | done 46096ea |
| A8 | `Sources/StenoCore/Onboarding/OnboardingState.swift`, `save(to:)` | The write is not atomic. Every other settings writer passes `.atomic`. | Add `options: .atomic`. | done 93a02b0 |
| A9 | `Sources/StenoCore/AppModel.swift`, `handleTranscriptSaved(_:)` | The parameter is `SavedTranscript?`. The one caller never passes nil. | Make the parameter non-optional. Remove the guard. | done 33a9eca |
| A10 | `Sources/StenoCore/Summarize/SummarizationProvider.swift`, `SummaryDecoding.extractJSONObject` | Internal. Only `decodeJSON` in the same file calls it. | Make it private. | done 46096ea |
| A11 | Doc comments in five files | Stale text. `CaptureStatusPill.swift` line 4 says "sidebar indicator". `ProviderSettingsViews.swift` line 4 and `SummarizationSettingsModel.swift` line 11 say "Settings window". `SubprocessRunner.swift` line 17 says kiro-cli runs under the default timeout; kiro-cli has its own 20 minute timeout. `SummarizationSettings.swift` `defaults` doc says the profile comes from `keyReference`; it comes from `awsProfileName`. | Correct each comment. | done b1fed5a |
| A12 | `Package.swift` line 10 and `AGENTS.md` layout table | "(later) feature modules" and "future feature modules". The modules exist. | Remove the stale words. | done b1fed5a |
| A13 | `openspec/specs/app-shell/spec.md`, Purpose | Says "exactly three navigable surfaces (Record, Notes, and Settings)". The requirements below say two pages. | Rewrite the Purpose to match the requirements. | done 1e61b58 |
| A14 | `openspec/specs/*/spec.md`, Purpose | Six specs still carry `TBD - created by archiving change ...`. `STATUS.md` lists this as a follow-up. | Write a two to four sentence Purpose for each: meeting-capture, notes-browser, onboarding-setup, summarization-settings, transcript-summarization, visual-design. | done 1e61b58 |
| A15 | `openspec/specs/summarization-settings/spec.md` line 56 | Says "from the Notes tab". The app has no tabs. | Change to "from the meeting list". | done 1e61b58 |
| A16 | `.gitignore` | `.claude/settings.local.json` is untracked local tool state and shows in `git status`. | Add `.claude/settings.local.json` to `.gitignore`. | done d251d29 |

## Group B: decide, then act

Each item needs an owner decision, an OpenSpec change, or both.
Record the decision in the Status column before any code changes.

| # | Location | Problem | Options | Status |
|---|---|---|---|---|
| B1 | `SummarizationSettingsModel.providerDisplayName` | No view reads it. Four tests assert it. `openspec/specs/summarization-settings/spec.md` line 97 requires a friendly provider name derived from the endpoint. The UI shows `ProviderFamily.displayName` instead. | (a) Delete the property and its tests, and rewrite the spec requirement. (b) Show it in the Details section of the AI Provider settings. Both need an OpenSpec change. | approved (a): delete and rewrite the spec |
| B2 | `SummarizationRequest.duration` | The coordinator sets it. `SummaryPrompt.userContent` never emits it. The prompt asks the model to report the duration "when present in the transcript", which it never is. | Add a `Duration:` header line to `userContent` when the value is set. Behavior change; needs an OpenSpec change and a test. | approved: add a Duration line |
| B3 | `OnboardingModel.isSetupNeeded` | Test-only. Five asserts use it. It duplicates `state.setupCompleted`. | Delete and repoint the asserts, or keep as a test convenience. | approved: delete |
| B4 | `MeetingObservation.transcriptText` | Test-only. | Delete and inline in the tests, or keep as a test convenience. | approved: delete |
| B5 | `ProviderFamily.openAICompatible`, `OpenAICompatibleProvider`, `ReasoningEffort` | Not reachable from the UI. Only a hand-edited settings file selects them. | Keep for file-configured users, or remove with their tests and a spec change. | dropped: kept, owner chose "Accept all as recommended"; the spec still promises the OpenAI-compatible family |
| B6 | `SummarizationSettings.summariesDirectoryPath` | Legacy override with no UI. `notesVaultPath` replaced it. | Keep, or remove with a migration in `normalized()` and a spec change. | dropped: kept, owner chose "Accept all as recommended"; no exact migration to notesVaultPath exists |
| B7 | `MeetingSummary` legacy JSON fields and the structured branch of `SummaryMarkdownRenderer` | The prompt asks for Markdown. The JSON path is defensive only. | Keep, or remove with its tests and a spec change. | dropped: kept, owner chose "Accept all as recommended"; the spec requires the structured model |
| B8 | `ZoomMeetingSource.parseConnectedElapsed` | This paid account shows "Time remaining" above 40:00. The parser clamps to 0, so no reset fires. A remaining time that jumps up (the host extends the meeting) lowers `elapsed` and can false-split. `STATUS.md` records this. | Needs its own OpenSpec change with a rule for a remaining-time jump. | approved: proposal and design only until a live reading exists |
| B9 | `KiroCLIProvider.summarize` | The whole prompt travels as one argv string. A transcript near 1 MB exceeds `ARG_MAX`. | Pass the prompt on stdin if kiro-cli accepts it. Verify with `kiro-cli chat --help` first. | approved: verify stdin, then switch |
| B10 | `ModelCatalog.options(for: .kiroCLI)` | Uses `KiroCLIProvider.runProcessDefault`, so a model list from Settings gets the 20 minute timeout and rewrites the agent file. | Give the list call a short timeout (about 15 seconds). | approved: short list timeout |
| B11 | `SummarizationCoordinator.handleSessionEnd` | Mode Off sets `enabled = false` and leaves `automaticOnEnd` true. The method enqueues a job that `runPipeline` then discards. | Add an `enabled` guard beside the `automaticOnEnd` guard, or leave it. | dropped: owner chose "Accept all as recommended"; the enabled guard in runPipeline already discards the job |
| B12 | `Tests/StenoTests/CaptureSettingsTests.swift`, `Tests/StenoTests/OnboardingTests.swift` | Build an `AppModel` with `SummarizationCoordinator.makeDefault()`. The tests read the real `~/.steno/summarization-settings.json`. | Inject a coordinator over a temporary directory, as `SummarizationTestSupport` does elsewhere. | approved: inject a temporary coordinator |
| B13 | `docs/session-seed-2026-09-13.md`, `docs/session-seed-2026-10-09.md` | Both are stale against `STATUS.md`. The 10-09 seed names WebEx captions as the next work; that work now lives on `fix-webex-caption-capture`. | Delete both, or move them to `docs/archive/`. | approved: delete |
| B14 | `.github/workflows/ci.yml` | The repository has no git remote. CI never runs. | Keep as intent for a future remote, or delete. | dropped: kept, owner chose "Accept all as recommended"; ready for a future remote |
| B15 | `.claude/`, `.codex/`, `.kiro/`, `.pi/` | Four copies of the OpenSpec skills and prompts. `.pi/` differs from the other three. | Keep all (each tool reads its own directory), or keep only `.pi/`. | dropped: kept, owner chose "Accept all as recommended"; each tool reads only its own folder |
| B16 | Branch `stash/webex-caption-capture` | Its tip is an ancestor of `main`. It holds no unique commit. `fix-webex-caption-capture` holds the five unique commits and `STATUS.md` covers it. | Delete the `stash/` pointer, or keep it as a bookmark. | approved: delete the pointer |
| B17 | `CHANGELOG.md` line 21 | Says transcripts go to `~/Library/Application Support/Steno/transcripts/`. They go to `~/.steno/transcripts/`. | Left unchanged on purpose. The owner's rule forbids manual CHANGELOG edits. | dropped: owner rule |
| B18 | `openspec/config.yaml` | `context` and `rules` are the empty template. | Fill `context` with the stack (Swift 6.1, SwiftUI, macOS 26, Swift Testing) and `rules` with the style rules (no dashes, one sentence per line, SHALL/MUST scenarios). | approved: fill config |
| B19 | `NotesBrowserModel.refresh()` | `coordinator.notesIndex()` reads every note file on the main actor. Only the transcript scan runs detached. `STATUS.md` records this. | Move the index read into the detached task, or cache the index. | approved: move the index read off the main actor |

## Skipped in this audit

- Live meeting checks on Zoom, WebEx, and Slack.
- Visual review of the snapshot PNGs.
- The code on `fix-webex-caption-capture`.
