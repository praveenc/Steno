## 1. Reproduce

- [x] 1.1 Owner's screenshots (2026-12-04): no notification for a settings change; the watching dot arriving from outside the capsule
- [x] 1.2 Tests that fail to build before each fix: `PulsingDotTests` (no `halo`), `SummarizerLinePropertyTests` (no `SummarizerLine`), `SavedIndicatorTests` (no `SavedIndicator`)

## 2. Fix

- [x] 2.1 `PulsingDot` from the clock; fault-injected (animated state back, halo never fades) and each caught
- [x] 2.2 `SavedIndicator` and `SavedBadge`, `onSaved` from user changes only; fault-injected (never hides, either model silent) and each caught
- [x] 2.3 `SummarizerLine`, the Settings row, and the popover line; fault-injected (off ignored, raw ids) and each caught
- [x] 2.4 Snapshot `settings-general-saved`; checked `popover-watching`

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; `openspec validate settings-feedback-and-summarizer-line --strict`
- [x] 3.2 No U+2014 or U+2013 in any touched file
- [x] 3.3 Installed 2026-12-04 10:32; through Accessibility: Settings > General reads "Summaries are written by" and "Kiro CLI, claude-opus-5.5"; stepping the wait from 15 to 30 showed "Saved" at 0.5 s and not at 3 s, and stepping back left the file at 15. The popover line was checked in the `popover-watching` snapshot only: an Accessibility press opens no popover from outside the app. The dot is checked by its tests; a still capture cannot show motion
- [x] 3.4 Commit on `fix/settings-feedback`, merge to `main`, archive
