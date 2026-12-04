## 1. Reproduce

- [x] 1.1 Audit evidence (2026-12-04): Manual mode backfilled; Off Summarize press left no status or log; each window reopen appended 12 skip lines (1188, 1200, 1212)
- [x] 1.2 `SummarizationTriggerPropertyTests` written first; all four tests fail on the unfixed code

## 2. Fix

- [x] 2.1 Backfill requires `automaticOnEnd`; fault-injected and caught
- [x] 2.2 `AppModel.backfill` runs once per process; fault-injected and caught
- [x] 2.3 `offSkipReason` status and log line, Notes banner; fault-injected and caught
- [x] 2.4 `summariesOff` disables Summarize, Re-summarize, the popover Summarize, and Summarize Last Transcript; fault-injected and caught

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build --build-tests` warning-free; `Scripts/swift.sh test` green three times
- [x] 3.2 Snapshots regenerated; the Notes snapshot is unchanged
- [x] 3.3 No U+2014 or U+2013 in any touched file
- [x] 3.4 `openspec validate fix-summarization-triggers --strict`, archive, commit
