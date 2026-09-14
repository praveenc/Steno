# Steno Static Audit Report

Date: 2026-09-13.
Format: ASD-STE100 (Simple Technical English, revision 9) style.
Status: findings only.
No code was changed.

## 1. Scope

This report gives the results of a static audit of the Steno application.
The audit examined all Swift sources, the tests, the OpenSpec specifications, and the packaging script.
The audit made no change to the code.
The build is clean.
All 385 tests pass.
The findings come from code reading, not from runtime tests.
Three independent audit passes covered capture, summarization, and the UI layer.
A second cross-check pass verified each finding against the source.

## 2. Defects: capture correctness

### D-01. A platform change does not split the session

Location: `Sources/StenoCore/Capture/CaptureSession.swift:120-147`.
The switch logic compares only the meeting id, the title, and the timer.
It does not compare the platform.
A WebEx meeting that starts after a Zoom meeting can write into the Zoom transcript.
Repair: make a different platform an unconditional switch signal.
Add a cross-platform test with identical generic titles and empty ids.

### D-02. A different platform's process keeps a dead session open

Location: `Sources/StenoCore/Capture/Sources/CompositeMeetingSource.swift:23-27`, `ZoomMeetingSource.swift:52-59`.
The composite source reports "running" when any platform's process runs.
Zoom reports "running" when the Zoom app is open with no meeting.
An idle Zoom app then holds a finished Slack or WebEx session open for the long grace period.
Repair: record which source made the active observation.
Ask only that source about liveness.

### D-03. Stop of polling does not close the session

Location: `Sources/StenoCore/Capture/CaptureEngine.swift:103-118`.
`stopPolling()` cancels only the timer task.
The writer, the coordinator, and the active session stay open.
The status can show "Recording" after the user turns the watcher off.
A later start can continue the stale transcript.
Repair: make one teardown path.
Cancel polling, finalize the transcript, and reset the coordinator.

### D-04. Quit does not finalize an active capture

Location: `Sources/StenoCore/Surfaces/MenuBarView.swift:76-77`, `Sources/Steno/StenoApp.swift`.
The Quit button calls `terminate` directly.
No termination handler exists.
A quit during a meeting loses the sidecar, the notification, and the automatic summary.
Repair: add a termination handler that calls `finishCurrentSession()` before exit.

### D-05. The saved-transcript signal dies with the main window

Location: `Sources/StenoCore/RootView.swift:109-111`.
Only `RootView` observes `engine.lastSaved`.
A closed window unmounts this observer.
Capture continues through the menu bar item, but automatic summarization stops.
Repair: move this wiring into `AppModel.start()`, which lives for the full process.

### D-06. A failed transcript write still reports success

Location: `Sources/StenoCore/Capture/CaptureEngine.swift:191-240`.
The engine counts lines in memory, not on disk.
Finalize publishes `lastSaved` and sends a notification when the disk file can be empty or stale.
`TranscriptWriter` also ignores a failed `createFile` result.
Repair: track write success.
Retry the full rewrite at finalize.
Publish only after success.

### D-07. Transcript filenames can collide

Location: `Sources/StenoCore/Capture/TranscriptFileName.swift:9-24`, `TranscriptStore.swift:16-23`.
Filenames use wall time with one-second precision.
The store does not test for an existing file.
A collision overwrites the earlier session.
Repair: reserve a path that does not exist.
Add a numeric suffix on collision.

### D-08. Deduplication drops real repeated speech

Location: `Sources/StenoCore/Capture/TranscriptAccumulator.swift:43-46, 108-116`.
A speaker-plus-text key stays blocked for 100 lines.
A second true "Alice: Yes" inside that window is lost.
This is contrary to `openspec/specs/meeting-capture/spec.md:43-52`.
Repair: deduplicate against the previous visible caption window, not a long content set.

### D-09. Progressive replacement can move a distinct utterance

Location: `Sources/StenoCore/Capture/TranscriptAccumulator.swift:48-63`.
A new line replaces any same-speaker prefix match in the last 20 lines.
"I agree with Bob" can overwrite an earlier, separate "I agree" at the old position.
Repair: permit growth only for the caption row still visible from the last poll.

### D-10. The timer-reset threshold has an off-by-one error

Location: `Sources/StenoCore/Capture/CaptureSession.swift:141`.
The documentation says a drop of 60 seconds or more splits the session.
The code uses a strict greater-than test.
An exact 60-second drop does not split.
Repair: change `>` to `>=`.
Add boundary tests at 59 and 60 seconds.

### D-11. The process grace can be shorter than the normal grace

Location: `Sources/StenoCore/Capture/CaptureSession.swift:70-74, 158-171`.
The process grace is fixed at 90 seconds.
The user can set the normal grace to 180 seconds.
A screen share can then split a meeting sooner than a closed app would.
Repair: use the larger of the two values.

### D-12. Reader defects lose speaker names

Zoom emits one line per cell, not per row; a split row loses its speaker.
Location: `Sources/StenoCore/Capture/Sources/ZoomMeetingSource.swift:178-193`.
Slack's exact-description search skips its role guard and can stop at a wrong node.
Location: `SlackMeetingSource.swift:118-126`, `AX/AXReading.swift:73-80`.
Slack drops single-word speaker names such as "Alice: hello".
Location: `SlackMeetingSource.swift:183-192, 238-273`.
WebEx accepts chrome lines such as "Status: Connected" after one valid line selects the element.
Location: `WebexMeetingSource.swift:191-224`.
Repair: aggregate Zoom rows before emit.
Role-gate Slack exact matches.
Accept plausible single-token names.
Share one line predicate between WebEx selection and parsing.

## 3. Defects: security

WARNING: the two defects below can put secret data in a plain-text file.

### S-01. A pasted provider key becomes an AWS profile name

Location: `Sources/StenoCore/Surfaces/SettingsView.swift:199-218`, `Summarize/SummarizationCoordinator.swift:255-263`, `Summarize/AWSCredentialResolver.swift:78-80`.
Settings shows a key field for the Bedrock SigV4 provider.
The resolver then returns the secret value, and the coordinator uses it as a profile name.
Error messages that contain this name go to the UI and to `~/.steno/logs/summarization.jsonl`.
Repair: permit only `.awsProfile` references for SigV4.
Hide the key field for this provider.
Do not echo the profile value into errors.

### S-02. Helper stderr goes into a permanent log without redaction

Location: `Sources/StenoCore/Summarize/AWSCredentialResolver.swift:205-208`, `SummarizationCoordinator.swift:207-213`.
The first 200 characters of `credential_process` stderr flow into the UI and the JSONL log.
AWS documentation warns that helpers can write sensitive data to stderr.
Repair: log only the exit status and a generic message.

### S-03. Unreadable settings fail open

Location: `Sources/StenoCore/Summarize/SummarizationSettings.swift:188-193`.
A corrupt or unreadable settings file loads as full defaults.
The defaults turn automatic summarization on.
A user who turned it off can then transmit transcripts without knowledge.
Repair: use defaults only for a missing file.
For a damaged file, disable automatic mode and show an error.

## 4. Defects: summarization

### D-13. Bedrock requests time out at 60 seconds

Location: `Sources/StenoCore/Summarize/HTTPTransport.swift:17-22`.
The transport uses `URLSession.shared`, which has a 60-second request timeout.
A long inference fails although the service is healthy.
AWS recommends a client read timeout of at least 3600 seconds for Claude on Bedrock.
Repair: give the Bedrock request a 3600-second timeout.

### D-14. Incomplete responses become full summaries

Location: `Sources/StenoCore/Summarize/OpenAICompatibleProvider.swift:26-52`, `AnthropicMessagesProvider.swift:48-71`, `BedrockRuntimeProvider.swift:50-88`.
The decoders ignore `status`, `stop_reason`, and `incomplete_details`.
A response cut by a token limit writes a partial note and records success.
Repair: decode the completion state.
Reject known incomplete states.
Add fixtures for token limits, refusals, and cancellation.

### D-15. A slash in a Bedrock model ARN breaks routing and signing

Location: `Sources/StenoCore/Summarize/BedrockRuntimeProvider.swift:57-60`, `AWSSigV4.swift:65, 125-138`.
The code treats the slash as a path separator instead of `%2F`.
Inference-profile and provisioned-model ARNs can fail routing or signature validation.
Repair: percent-encode the model id as one path label.
Sign the same encoded path without double encoding.

### D-16. A note that contains a JSON example loses its body

Location: `Sources/StenoCore/Summarize/SummarizationProvider.swift:135-160`.
The parser extracts any first-to-last brace span and accepts a partial match.
A valid Markdown note with a JSON code block collapses to that fragment.
Repair: prefer Markdown when a Markdown heading exists.
Restrict JSON recovery to full-JSON payloads.

### D-17. Note files can overwrite each other

Location: `Sources/StenoCore/Summarize/SummaryStore.swift:76-95`.
The store checks the base filename once.
The suffixed candidate is not checked.
A third same-title meeting in one minute overwrites the second.
The write is also not atomic.
Repair: probe candidates until a free path exists.
Write atomically.

### D-18. A failed Keychain deletion reports success

Location: `Sources/StenoCore/Summarize/SummarizationSettingsModel.swift:185-191`.
The model ignores the deletion error and changes the reference.
The credential stays stored while the UI shows it removed.
Repair: change the reference only after a successful deletion.
Show the error.

### D-19. Model migration overwrites a deliberate choice

Location: `Sources/StenoCore/Summarize/SummarizationSettings.swift:140-145`.
The migration compares only the model value.
A user who selects the still-listed former default loses that choice on each load.
Repair: gate the migration with a persisted version marker.

### D-20. Subprocess control has three weaknesses

Location: `Sources/StenoCore/Summarize/SubprocessRunner.swift`.
The timeout kills only the root process; descendants that hold the pipes survive.
Output collection is unbounded; a noisy child can exhaust memory before the deadline.
The continuation has no cancellation handler; a closed Settings pane does not stop the child.
The launch-failure path also leaves the stderr reader blocked on an open pipe.
Repair: use a process group.
Bound the output.
Add cancellation support.
Start the stderr reader only after a successful launch.

### D-21. A cancelled model-list task can show wrong models

Location: `Sources/StenoCore/Surfaces/SettingsView.swift:62, 324-326`.
The load publishes its result without a cancellation or identity check.
A slow Kiro list can overwrite the Bedrock picker after a provider switch.
Repair: compare the provider before assignment.
Stop on cancellation.

## 5. Gaps

### G-01. AX polling can freeze the UI

The tick runs on the main actor and does synchronous cross-process IPC.
No messaging timeout is set.
Location: `Sources/StenoCore/Capture/AX/AXReading.swift:44-63`, `CaptureEngine.swift:11, 145-152`.
Repair: read the tree on a worker.
Set `AXUIElementSetMessagingTimeout`.
Return an immutable snapshot to the main actor.

### G-02. No retry exists for transient HTTP failures

Each provider sends once and fails every non-2xx response.
One 429 or 503 loses the summary.
Repair: add a bounded retry with jitter that obeys `Retry-After`.

### G-03. The credential_process contract is not validated

The decoder ignores `Version` and `Expiration` and accepts empty keys.
Location: `Sources/StenoCore/Summarize/AWSCredentialResolver.swift:175-188`.
Profile-file read failures also collapse to "missing" through `try?`.
Location: `AWSCredentialResolver.swift:90-99`.
Repair: require version 1, non-empty keys, and a valid future expiration.
Ignore only file-not-found; report other read failures with a sanitized error.

### G-04. Several writes are not atomic, and save errors are silent

Capture settings, summarization settings, and the sidecar use plain writes.
The models mutate memory first and discard the save error.
Location: `Capture/CaptureSettings.swift:66-73`, `Capture/TranscriptSidecar.swift:53-60`, `Summarize/SummarizationSettings.swift:196-203`, `Summarize/SummarizationSettingsModel.swift:301-303`.
Repair: use atomic writes.
Surface persistence failures.

### G-05. The coordinator still does file I/O on the main actor

Transcript reads, note scans, note writes, and log appends run under `@MainActor`.
Location: `Sources/StenoCore/Summarize/SummarizationCoordinator.swift:132-214`.
Repair: move the file work off the main actor.
Return only status changes to it.

### G-06. Overlapping Notes refreshes can restore stale state

No generation token protects the assignment after the detached scan.
Location: `Sources/StenoCore/Summarize/NotesBrowserModel.swift:112-122`.
Repair: track a refresh generation and apply only the newest result.

### G-07. Accessibility has six verified gaps

VoiceOver rows offer invalid actions during summarization.
Location: `Sources/StenoCore/Surfaces/NotesView.swift:215-222, 266-270`.
Summarization completion is never announced.
Location: `SummarizationStatusView.swift:14-49`.
The menu bar status reads as fragments.
Location: `MenuBarView.swift:38-49`.
Titles and metadata truncate at large text sizes.
Location: `NotesView.swift:192-196, 245-259`.
Capture controls use "Click for details" as their label.
Location: `CaptureStatusPill.swift:54-60, 187, 242`.
Onboarding step changes move no focus and give no announcement.
Location: `OnboardingView.swift:27-93`.

### G-08. Timestamps are ambiguous across a DST change

Stamps have no timezone offset.
The fall-back hour can give a wrong or negative duration.
Location: `Sources/StenoCore/Capture/TranscriptTimestamp.swift`.
Repair: write ISO 8601 timestamps with an offset or UTC marker.
Retain legacy parsing.

### G-09. Test and CI coverage misses critical paths

CI never runs `bundle.sh`; a broken plist or signature can merge green.
Render tests skip Provider and Advanced Settings, denied-permission onboarding, and menu bar variants.
No pure per-platform observation builder exists, although the spec requires one.
Spec location: `openspec/specs/meeting-capture/spec.md:188-194`.
Model discovery reuses the 20-minute summary deadline instead of the 3-minute helper deadline.
Location: `Sources/StenoCore/Summarize/ModelCatalog.swift:51-60`.

### G-10. Specs and code disagree in three places

The spec names Sonnet 4.6 as the default; the code uses Opus 4.6.
Spec location: `openspec/specs/transcript-summarization/spec.md:78-83`.
The spec describes JSON-first Kiro output; the prompt is Markdown-first.
Spec location: `transcript-summarization/spec.md:202`.
The spec says key removal restores an environment reference; the code restores the AWS profile.
Spec location: `openspec/specs/summarization-settings/spec.md:17-22`.
Repair: reconcile through an OpenSpec change, or revert code where the spec stays authoritative.

## 6. Improvements

- Delete the dead `TranscriptWriter.append` and `close` methods and their append-only tests.
- Correct the stale placeholder comment on `NullMeetingSource`; the type itself is used by tests.
- Let `bundle.sh` read a `SIGN_IDENTITY` variable; the README documents a workflow the script does not support.
- Make Slack diagnostics dump capped trees for all windows and separate "no container" from "container parsed empty".

## 7. Verified correct (rejected false positives)

The audit examined and rejected these candidates.
SigV4 payload hashing, session-token signing, and the HMAC derivation chain are correct.
The `SubprocessRunner` continuation cannot double-resume; `ResumeOnce` serializes the paths.
The `DataBox` stderr handoff is ordered by a `DispatchGroup`.
The transcript in kiro-cli argv is an explicitly recorded design decision.
The `credential_process` command tokenization without shell expansion is a recorded tradeoff.
The model catalog nonthrowing fallback is intentional and pinned by tests.
The summarization log's best-effort write is intentional.

## 8. Recommended sequence

1. Fix the two security leaks first (S-01, S-02) and the fail-open settings load (S-03).
2. Fix the session-boundary defects (D-01 to D-05); these lose or merge meetings today.
3. Fix the Bedrock timeout (D-13); the default provider fails on every long summary.
4. Fix the data-loss writers (D-06, D-07, D-17, G-04).
5. Schedule the rest as normal hardening work.

## 9. Caveats

Every finding comes from static reading, cross-checked by a second pass.
No finding is reproduced at runtime yet.
Per the repository workflow, each fix batch must go through an OpenSpec change before implementation.
