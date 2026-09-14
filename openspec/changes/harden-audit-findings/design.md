## Context

`docs/static-audit-report-2026-09-13.md` lists 21 defects, 10 gaps, and four improvements from a static read of the codebase.
Every finding was re-read against the current source before this design was written.
The report predates the `add-anthropic-provider` change, which already fixed its G-10 third item (key removal now reverts per family).

The report's own sequencing (section 8) is followed: security first, then session boundaries, then the Bedrock timeout, then the data-loss writers.
Everything else is deferred, with the reason recorded below, so the diff stays reviewable and each remaining item gets a change sized to it.

Constraints unchanged from the rest of the repo: no secret in any file or log; `@MainActor @Observable` models; Swift 6.1 strict concurrency; every new rule ships with a test that was shown to fail without it.

## Goals / Non-Goals

**Goals:**

- Close the three security findings so no path exists from a stored key or a helper's stderr to the UI or `summarization.jsonl`, and so a damaged settings file cannot re-enable transmission.
- Close the five session-boundary defects that lose or merge meetings today, plus the two threshold nits found beside them.
- Stop the transport from failing every long Bedrock summary.
- Make the note store, the settings files, and the sidecar safe against overwrite and torn writes.
- Correct the one spec line the code contradicts (the default model).
- Delete the two dead writer methods and fix the stale comment.

**Non-Goals (deferred, each with why):**

- D-06, publish-after-failed-write: `TranscriptWriter.rewrite` is already atomic, so the audit's "empty or stale file" case needs the rename itself to fail. The remaining gap (finalize publishes `lastSaved` without checking the last rewrite succeeded) is real but needs a writer seam that can inject a failure; own change.
- D-07, transcript filename collision: needs a `switched` outcome within the same wall-clock second. Real (the Anthropic-era `CaptureContextTests` show two ticks can share a second) but the fix belongs with a `TranscriptStore` reservation test; own change.
- D-08, D-09, D-12, accumulator and reader semantics: the audit reasons about them statically. The dedup window and progressive-replacement rules were tuned against live captures (NoteBuddy parity); changing them without caption fixtures from a real meeting risks re-introducing the fragmenting they prevent. Needs recorded AX dumps first.
- D-14, incomplete responses: needs fixture bodies for `stop_reason: max_tokens`, `refusal`, and `incomplete_details` from each provider. Own change.
- D-15, slash in Bedrock ARN: the curated list uses `global.` inference-profile ids, which have no slash. Real for a user who pastes a full ARN as a Custom model; own change with SigV4 known-answer coverage.
- D-16, JSON span inside a Markdown note: `decodeJSON` already rejects a parse that is not `isNonTrivial`, so a code block that is not a valid `MeetingSummary` already falls through to Markdown. The remaining case (a JSON block that *does* parse as a plausible summary) is narrow; deferred.
- D-19, migration overwrites a re-chosen former default: the audit is right that it does. Fixing it needs a persisted version marker, which is a settings-format change; own change.
- D-20, D-21, subprocess and model-list races: correctness under cancellation; own change with `SubprocessRunner` tests.
- G-01 (AX off main actor): needs an Instruments trace first, as recorded in `STATUS.md`. G-02 (retry), G-03 (credential_process contract), G-05 (coordinator I/O), G-06 (refresh generation), G-07 (six accessibility items), G-08 (DST stamps), G-09 (CI and coverage gaps): each is a normal hardening change.
- G-10 item 2 (the kiro spec says "extracts the JSON object" while the prompt is Markdown-first): the code path still does extract JSON when present and falls back to Markdown, so the sentence is incomplete rather than wrong. Fold into the D-16 change.
- Improvements 3 and 4 (`SIGN_IDENTITY` in `bundle.sh`, Slack diagnostics scope): tooling; own change.

## Decisions

### S-01: two cuts, not one

The key field is hidden while Bedrock is selected (a UI cut), and `defaultProviderFactory` builds the Bedrock provider from `settings.awsProfileName` rather than from the `token` argument (a wiring cut).
Either alone closes the reported path; both are kept because they guard different things.
The UI cut stops a user from pasting a key where it means nothing.
The wiring cut stops any key reference, however it got there (an older settings file, a future provider switch), from being read as a profile.
`KeyResolver.resolve(.awsProfile)` still returns the profile as a sentinel so the coordinator's "not configured" guard is unchanged.
Alternative: make `KeyResolver` refuse a `.keychain` reference under the Bedrock family.
Rejected: it couples the resolver to the family, and the factory is the one place that knows what Bedrock needs.

### S-02: exit status plus a fixed sentence

Both `failure:` closures (credential_process and kiro-cli) drop the stderr prefix.
kiro-cli keeps its "run kiro-cli login" hint since that is the common cause.
Alternative: redact patterns that look like secrets.
Rejected: allowlisting is the only safe shape for text that goes to a permanent log, and the exit status is enough to debug locally (the helper's own output is in the user's terminal).

### S-03: fail closed on a damaged file, defaults on a missing one

`SummarizationSettings.load` distinguishes "no file" (`Data(contentsOf:)` throws with `NSFileReadNoSuchFileError`) from "file present but unreadable or undecodable".
The first returns `.defaults`; the second returns `.defaults` with `enabled = false`.
The file is not rewritten, so the user's original bytes stay for inspection.
Alternative: surface an alert.
Deferred: the coordinator already logs `notConfigured` when disabled, which is visible in Settings; an alert is UI work for the next pass.

### D-01: platform is a switch signal like id and title

`platformSwitch = session.platform != obs.platform`, OR'd into the existing condition.
The composite source already checks Zoom, then WebEx, then Slack in order, so a WebEx observation while a Zoom session is active means Zoom returned nil first; that is a real platform change, not a probe artifact.

### D-02: the composite asks only the active platform

`MeetingSource.isCaptureProcessRunning()` gains a `for platform: MeetingPlatform` parameter.
Each concrete source answers only for its own platform (Zoom returns its app check for `.zoom`, false otherwise; WebEx and Slack keep the protocol default of false).
`CompositeMeetingSource` forwards the query.
`CaptureEngine.tick` passes `coordinator.current?.platform`; with no active session the question is moot and the answer is false.
Alternative: record which source produced the observation.
Rejected: the session already carries the platform, and the source list is keyed by platform, so no new state is needed.

### D-03 and D-04: one teardown path, two callers

`stopPolling()` calls `finishCurrentSession()` after cancelling the timer, so the engine is idle with no open writer.
`AppModel.start()` registers for `NSApplication.willTerminateNotification` and calls `engine.finishCurrentSession()`.
SwiftUI's `Window` scene gives no `applicationShouldTerminate` hook; the notification fires on every quit path (menu bar button, Command-Q, Dock) and the engine's finalize is synchronous, so the file and sidecar are written before the process ends.
The summary that would have been queued will not run (the process is exiting); it is picked up by launch-time backfill, which is the existing contract for that case.

### D-05: the engine notifies the app model directly

`CaptureEngine` gains `var onTranscriptSaved: ((SavedTranscript) -> Void)?`, called at the end of `finalize` after `lastSaved` is set.
`AppModel.start()` assigns it.
`RootView`'s `.onChange(of: lastSaved)` is removed.
`lastSaved` itself stays observable for the menu bar and status views.
Alternative: `withObservationTracking` in the model.
Rejected: it re-registers per change and is easy to get wrong; a plain callback is what the engine already does for `notifier`.

### D-10 and D-11: two one-liners with boundary tests

`>` becomes `>=`, matching the doc comment and the spec's "at least".
`handleNoMeeting` uses `max(processRunningGrace, graceWindow)` when the process is running.
Tests at 59 and 60 seconds, and at a 180 second grace with the 90 second process hold.

### D-13: an hour per request on the production session

`URLSessionTransport.init()` defaults to a session whose `timeoutIntervalForRequest` is 3600 and `timeoutIntervalForResource` is 3600.
Only the production factory uses it; tests inject `FakeTransport`.
Alternative: per-provider timeouts.
Rejected: every provider here is a long inference; one number is enough until one is not.

### D-17: probe until free, write atomically

`SummaryStore.write` tries the base name, then the time-suffixed name, then `base stamp-2`, `-3`, and so on, skipping any path whose frontmatter `source` is a different transcript.
A path whose source is this transcript is reused (that is the re-summarize case).
The write uses `.atomic`.

### D-18: revert only after the deletion succeeds

`removeKey()` throws through; the model catches, leaves `settings` alone, and sets a new `lastKeyError: String?` that `KeySourceRow`'s parent can show.
`FakeSecrets` gains a `failRemove` flag for the test.

### G-04: `.atomic` on the three plain writes

`CaptureSettings.save`, `SummarizationSettings.save`, `TranscriptSidecar.write`.
The models still discard the save error; surfacing it is UI work deferred with S-03's alert.

### G-10 item 1: the spec follows the code

The spec's `claude-sonnet-4-6` default is from before the Opus bump; `previousBedrockDefaultModel` documents the bump.
The spec is corrected to `claude-opus-4-6`.

### Dead code

`TranscriptWriter.append` and `close` have no production caller since the atomic rewrite landed.
Deleted along with `appendWritesLines` and the empty-append test.
`NullMeetingSource`'s comment says "placeholder until the platform sources are implemented"; it is the test double for an engine with no source, and the comment now says so.

## Risks / Trade-offs

- [Hiding the Bedrock key field removes a control some user relied on] → It never did anything correct under Bedrock; the AWS profile field is the real control and stays.
- [Dropping stderr makes a credential_process failure harder to debug] → The exit status is kept, and the helper's output is visible in the user's own terminal; the log is not the place for it.
- [Fail-closed on a damaged file surprises a user who did want summaries] → Settings shows summarization off and the log says notConfigured; turning it back on rewrites a clean file.
- [Platform switch on a transient probe] → The composite returns the first source with an observation, in a fixed order; a platform change in that answer means the earlier platform returned nil, which is the same signal that would end the session anyway.
- [Finalize on quit runs on the main actor during termination] → `finalize` is synchronous file I/O of one transcript and one sidecar; well inside the window macOS gives a terminating app.
- [3600 second timeout leaves a dead connection open for an hour] → Only when the server stops responding without closing; the single-flight queue means at most one such request at a time, and `timeoutIntervalForResource` bounds it.
- [Probe loop for note paths is unbounded] → It advances an integer suffix; a directory would need thousands of same-minute same-title notes to matter.

## Migration Plan

No data migration.
The `isCaptureProcessRunning(for:)` signature change touches every `MeetingSource` conformer, including the test fakes; the compiler enforces completeness.
Rollback is a revert of the branch.

## Open Questions

- None blocking. The deferred list above is the backlog.
