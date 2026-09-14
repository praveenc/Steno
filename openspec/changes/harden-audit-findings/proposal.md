## Why

A static audit of the codebase (`docs/static-audit-report-2026-09-13.md`) found three findings that can put secret data or unexpected transcripts on the wire, five session-boundary defects that lose or merge meetings today, a transport timeout that fails every long Bedrock summary, and a handful of writers that can overwrite or half-write a file.
Every finding below was re-verified against the source before being accepted; the report's remaining items are real but each needs its own change, and they are recorded as deferred in the design.

## What Changes

Security (report S-01 to S-03):

- The Settings key field is hidden while Amazon Bedrock is selected, and the Bedrock provider is built from the remembered AWS profile name rather than from whatever the key resolver returned, so a pasted secret can never be used as, or logged as, a profile name.
- Subprocess failures (`credential_process`, kiro-cli) report only the exit status and a fixed sentence; helper stderr no longer reaches the UI or the permanent log.
- A settings file that exists but cannot be read or decoded loads with summarization disabled instead of with the automatic-on-end default, so a damaged file cannot silently turn transmission back on.

Session boundaries (D-01 to D-05, D-10, D-11):

- A change of meeting platform is an unconditional session switch.
- Only the platform that produced the active session can hold that session open on the process-running grace; an idle Zoom app no longer keeps a finished WebEx or Slack session alive.
- Turning watching off finalizes the active session; the status can no longer read "Recording" with the watcher stopped.
- Quitting the app finalizes the active session first, so the transcript sidecar, the saved notification, and the automatic summary are not lost.
- The saved-transcript signal is wired at the app model, which lives for the whole process, so automatic summarization keeps working with the main window closed.
- A timer drop of exactly the threshold splits, matching the documented "at least".
- The process-running grace is never shorter than the user's configured grace window.

Summarization and storage (D-13, D-17, D-18, G-04, G-10):

- The HTTP transport allows an hour per request, per AWS guidance for long Claude inferences, instead of URLSession's 60 second default.
- Note files probe for a free path (base, then timestamped, then numbered) and are written atomically.
- Removing a stored key changes the reference only after the Keychain deletion succeeds, and surfaces a failure.
- Capture settings, summarization settings, and the transcript sidecar are written atomically.
- The `transcript-summarization` spec names the default model the code has used since the Opus bump.

Housekeeping (report section 6):

- Delete the unused `TranscriptWriter.append` and `close` and their tests; correct the stale `NullMeetingSource` comment.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: Capture session lifecycle gains a platform-change switch signal, a per-platform process-running hold, the exact-threshold split, and the process grace floor; Automatic watching and resume states that disabling watching finalizes the active session; a new requirement covers finalize on quit.
- `summarization-settings`: Provider key entry and secure storage states the key field is absent for Amazon Bedrock; Removing a stored key requires a successful deletion before the reference changes.
- `transcript-summarization`: Summarization configuration and defaults corrects the default model and adds the damaged-file rule; Best-effort summarization pipeline gains the request timeout and the stderr redaction; Provider authentication and key handling states the SigV4 path never consults the bearer key.
- `notes-browser`: Obsidian-native note format states that a note is never overwritten by a different transcript's note and is written atomically.

## Impact

- `Sources/StenoCore/Capture/CaptureSession.swift`, `CaptureEngine.swift`, `Sources/CompositeMeetingSource.swift`, `MeetingSource.swift`, `NullMeetingSource.swift`, `TranscriptStore.swift`, `TranscriptSidecar.swift`, `CaptureSettings.swift`.
- `Sources/StenoCore/AppModel.swift`, `RootView.swift`.
- `Sources/StenoCore/Summarize/SummarizationCoordinator.swift`, `SummarizationSettings.swift`, `SummarizationSettingsModel.swift`, `HTTPTransport.swift`, `SummaryStore.swift`, `AWSCredentialResolver.swift`, `KiroCLIProvider.swift`.
- `Sources/StenoCore/Surfaces/SettingsView.swift`, `OnboardingView.swift`.
- Tests across `CaptureTests`, `CaptureEngineTests`, `SummarizationSettingsModelTests`, `SummarizationConfigTests`, `SummaryStoreTests`, `AWSCredentialResolverTests`, `SubprocessRunnerTests`, `CaptureSettingsTests`.
- No new dependencies, no settings file format change, no change to the providers' request bodies.
