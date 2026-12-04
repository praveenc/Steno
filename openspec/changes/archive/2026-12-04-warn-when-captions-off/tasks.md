## 1. Reproduce

- [x] 1.1 Read Slack's log and the Slack diagnostic for the 2026-12-03 11:57 huddle: detected, captions never turned on, no transcript
- [x] 1.2 `NoCaptionsPropertyTests`: seeded meetings with no captions, early captions, late captions, and two meetings in a row; fail to build against the current engine (no warning exists)
- [x] 1.3 `GraceWindowRangeTests`: default 15, floor 15, any stored value lands on a 15 second step in range, and stepping down reaches 15; fail on current code (263 issues)

## 2. Fix

- [x] 2.1 Engine: `noCaptionsAfter` 15 s, `captionsMissing`, one `captionsMissing` notification per session, cleared by a caption, a new session, and finalize
- [x] 2.2 Status: `CapturePillState.noCaptions` in the capsule, menu bar, and help text
- [x] 2.3 Grace: floor and default 15, rounding to steps, coordinator default 15, Settings footer
- [x] 2.4 Migration: an unversioned stored 30 loads as 15; saves carry `version: 2`
- [x] 2.5 Fault-inject 2.1 to 2.4 (warn every poll, never clear, no per-session reset, no time limit, not cleared at end, floor 30, no step rounding, default 60, capsule ignores the flag, migrate versioned files, never migrate) and confirm each is caught

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; `openspec validate warn-when-captions-off --strict`
- [x] 3.2 No U+2014 or U+2013 in any touched file
- [x] 3.3 Install (2026-12-04 09:28); Settings reads `15 seconds` with the stored 30 migrated, and shows the new footer (read through Accessibility). A live huddle with captions off was not run: the owner works with captions on for now; the warning is covered by the property tests and the `notes-no-captions` and `menubar-no-captions` snapshots
- [x] 3.4 Commit on `fix/no-captions-warning` inside the container, merge to `main`, archive
