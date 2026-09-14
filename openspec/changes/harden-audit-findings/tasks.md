## 1. Security

- [ ] 1.1 `defaultProviderFactory` builds `BedrockRuntimeProvider` from `settings.awsProfileName` (empty means default), ignoring `token`; hide the key section in `SettingsView.providerForm` and `OnboardingView.keySection` while `selectedProvider == .bedrockRuntimeSigV4`
- [ ] 1.2 Coordinator test: Bedrock family with a `.keychain` reference holding a known secret; assert the resolver is asked for the persisted profile name and the secret string appears in no status, log line, or request
- [ ] 1.3 Drop the stderr prefix from the `failure:` closures in `AWSCredentialResolver.runProcessDefault` and `KiroCLIProvider.runProcessDefault`; keep the exit status and the fixed hint
- [ ] 1.4 Test each closure with a stderr payload and assert the message carries the status and not the payload
- [ ] 1.5 `SummarizationSettings.load` returns `.defaults` for a missing file and `.defaults` with `enabled = false` for a present-but-unreadable or undecodable file; do not rewrite the file
- [ ] 1.6 `SummarizationConfigTests`: garbage bytes load disabled; a missing path loads the defaults with enabled true; the garbage file is byte-identical after the load
- [ ] 1.7 Fault-inject 1.2, 1.4, 1.6

## 2. Session boundaries

- [ ] 2.1 `SessionCoordinator.advance`: add `platformSwitch = session.platform != obs.platform` to the switch condition
- [ ] 2.2 `CaptureTests`: Zoom session, then a WebEx observation with empty id and the same generic title; expect `.switched`
- [ ] 2.3 Change `MeetingSource.isCaptureProcessRunning()` to `isCaptureProcessRunning(for platform: MeetingPlatform) -> Bool` with a default of false; Zoom answers only for `.zoom`; composite forwards; `FakeMeetingSource` and `NullMeetingSource` updated; `CaptureEngine.tick` passes `coordinator.current?.platform` and treats nil as false
- [ ] 2.4 `CaptureTests` or `CaptureEngineTests`: a Slack session loses its meeting while a fake Zoom source reports running; expect the session to end on the ordinary grace, not the process grace
- [ ] 2.5 `CaptureEngine.stopPolling()` calls `finishCurrentSession()` after cancelling the timer
- [ ] 2.6 `CaptureEngineTests`: start a session via `tick`, call `stopPolling()`, assert `activeSession == nil`, `phase == .idle`, `lastSaved` set, sidecar present
- [ ] 2.7 `AppModel.start()` observes `NSApplication.willTerminateNotification` and calls `engine.finishCurrentSession()`; keep the token so it can be removed in tests
- [ ] 2.8 Test: post the notification on a model with an active session; assert finalize ran (sidecar exists, `lastSaved` set)
- [ ] 2.9 `CaptureEngine.onTranscriptSaved: ((SavedTranscript) -> Void)?` invoked at the end of `finalize`; `AppModel.start()` assigns it to `handleTranscriptSaved`; remove the `.onChange(of: lastSaved)` from `RootView`
- [ ] 2.10 Test: engine with the callback set finalizes; the callback receives the same `SavedTranscript` as `lastSaved`; `CaptureContextTests` switched to drive through the callback rather than calling `handleTranscriptSaved` directly
- [ ] 2.11 `>` to `>=` on the connected-reset drop; `handleNoMeeting` uses `max(processRunningGrace, graceWindow)` when the process runs
- [ ] 2.12 `CaptureTests`: drops of 59 and 60 from a prior of 200 (continue, switch); grace 180 with process running, no meeting for 120 seconds, expect the session still open
- [ ] 2.13 Fault-inject 2.2, 2.4, 2.6, 2.8, 2.10, 2.12

## 3. Summarization and storage

- [ ] 3.1 `URLSessionTransport.init()` defaults to a session with `timeoutIntervalForRequest` and `timeoutIntervalForResource` of 3600; expose the value as a static so a test can read it
- [ ] 3.2 Test: the default transport's session configuration carries the 3600 second timeouts
- [ ] 3.3 `SummaryStore.write`: probe base, then time-suffixed, then `base stamp-N`; reuse a path whose source is this transcript; write with `.atomic`
- [ ] 3.4 `SummaryStoreTests`: three different transcripts, same title, same minute; all three notes exist afterward with distinct names and the first two are unchanged
- [ ] 3.5 `SummarizationSettingsModel.removeKey()`: on a thrown deletion, leave `settings` unchanged and set `lastKeyError`; on success, clear it and revert per family; `FakeSecrets` gains `failRemove`
- [ ] 3.6 `SummarizationSettingsModelTests`: with `failRemove`, the reference still points at the Keychain and `lastKeyError` is set; `SettingsView` shows `lastKeyError` under the key row when present
- [ ] 3.7 `.atomic` on `CaptureSettings.save`, `SummarizationSettings.save`, `TranscriptSidecar.write`
- [ ] 3.8 Fault-inject 3.2, 3.4, 3.6

## 4. Housekeeping

- [ ] 4.1 Delete `TranscriptWriter.append` and `close`, the two `close()` calls in `CaptureEngine.finalize`, and the append tests in `CaptureEngineTests`
- [ ] 4.2 Rewrite the `NullMeetingSource` doc comment as the no-source test double it is
- [ ] 4.3 Move `docs/static-audit-report-2026-09-13.md` into the change directory as `audit-report.md` so it archives with the change, and add a `disposition.md` beside it mapping every finding to fixed-here or deferred-with-reason

## 5. Verify and ship

- [ ] 5.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green; `~/.steno/logs/summarization.jsonl` line count unchanged
- [ ] 5.2 No U+2014 or U+2013 in any touched file
- [ ] 5.3 Commit by concern inside the container: fix(security) for group 1, fix(capture) for 2.1 to 2.4 and 2.11, fix(capture) for 2.5 to 2.10, fix(summarize) for group 3, chore for group 4, docs(openspec) for the artifacts; each commit builds and passes alone
- [ ] 5.4 Update `STATUS.md`
- [ ] 5.5 Validate strictly; merge fast-forward to `main`; archive on `main`; `openspec validate --specs`; commit the archive
- [ ] 5.6 `Scripts/bundle.sh`; reinstall; launch; confirm no crash report; confirm the process exits cleanly on quit from the menu bar with a session active is not testable here (needs a live meeting) and is recorded for the user
