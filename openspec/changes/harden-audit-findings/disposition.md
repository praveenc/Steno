# Audit disposition

One line per finding in `audit-report.md`, stating what this change does with it.
"Fixed" means a code change and a test in this change.
"Deferred" means verified real, left for its own change, with the reason in `design.md` under Non-Goals.
"Rejected" means the source does not have the defect described.

## Security

| Finding | Disposition |
|---|---|
| S-01 pasted key becomes an AWS profile | Fixed: key field hidden under Bedrock; factory reads the persisted profile name, never the resolved token |
| S-02 helper stderr in the permanent log | Fixed: exit status and a fixed sentence only |
| S-03 unreadable settings fail open | Fixed: damaged file loads disabled; missing file still loads defaults |

## Capture

| Finding | Disposition |
|---|---|
| D-01 platform change does not split | Fixed |
| D-02 another platform's process holds a dead session | Fixed: `isCaptureProcessRunning(for:)` asks only the active platform |
| D-03 stop of polling leaves the session open | Fixed: `stopPolling` finalizes |
| D-04 quit does not finalize | Fixed: `willTerminateNotification` finalizes |
| D-05 saved-transcript signal dies with the window | Fixed: engine callback wired in `AppModel.start()` |
| D-06 failed write still reports success | Deferred: rewrite is already atomic; the publish-after-failure gap needs an injectable writer failure |
| D-07 transcript filename collision | Deferred: needs a store-level reservation and a same-second switch test |
| D-08 dedup drops repeated speech | Deferred: needs live caption fixtures before changing tuned behavior |
| D-09 progressive replacement moves an utterance | Deferred: same as D-08 |
| D-10 threshold off by one | Fixed: `>=` with 59 and 60 second tests |
| D-11 process grace shorter than user grace | Fixed: `max` of the two |
| D-12 reader defects lose speaker names | Deferred: four reader changes needing per-platform fixtures |

## Summarization

| Finding | Disposition |
|---|---|
| D-13 60 second transport timeout | Fixed: 3600 seconds on the production session |
| D-14 incomplete responses become summaries | Deferred: needs stop-reason fixtures per provider |
| D-15 slash in Bedrock ARN | Deferred: curated ids have no slash; a pasted ARN does; needs SigV4 coverage |
| D-16 JSON example loses the note body | Deferred: `isNonTrivial` already rejects most cases; the residual case is narrow |
| D-17 note files overwrite each other | Fixed: probe until free, atomic write |
| D-18 failed Keychain deletion reports success | Fixed: reference changes only on success; error surfaced |
| D-19 migration overwrites a re-chosen default | Deferred: needs a persisted version marker (format change) |
| D-20 subprocess control weaknesses | Deferred: own change with `SubprocessRunner` tests |
| D-21 cancelled model-list task shows wrong models | Deferred: own change |

## Gaps

| Finding | Disposition |
|---|---|
| G-01 AX polling on the main actor | Deferred: needs an Instruments trace first (already in `STATUS.md`) |
| G-02 no HTTP retry | Deferred |
| G-03 credential_process contract unvalidated | Deferred |
| G-04 non-atomic writes | Fixed for the three writers named; surfacing save errors deferred with S-03's alert |
| G-05 coordinator I/O on the main actor | Deferred |
| G-06 overlapping Notes refresh | Deferred |
| G-07 six accessibility gaps | Deferred: own change |
| G-08 DST-ambiguous stamps | Deferred: format change |
| G-09 CI and coverage gaps | Deferred |
| G-10 spec and code disagree | Item 1 fixed (default model). Item 2 folded into D-16. Item 3 was fixed by `add-anthropic-provider` before this change |

## Improvements

| Item | Disposition |
|---|---|
| Dead `TranscriptWriter.append` and `close` | Fixed: deleted with their tests |
| Stale `NullMeetingSource` comment | Fixed |
| `SIGN_IDENTITY` in `bundle.sh` | Deferred: tooling |
| Slack diagnostics scope | Deferred: tooling |
