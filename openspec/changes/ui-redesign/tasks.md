## 1. Spec delta

- [x] 1.1 Read every requirement in `app-shell`, `notes-browser`, `meeting-capture`, `summarization-settings`, `visual-design`, and `onboarding-setup` against the redesigned code, and list the ones it contradicts
- [x] 1.2 Write each contradicted requirement in full under MODIFIED, keeping every scenario that still holds and renaming the ones whose subject changed (category rail to section picker, stat line to subtitle, non-Notes surface to Settings)
- [x] 1.3 Add the no-summary filter (`notes-browser`) and accent contrast (`visual-design`) as new requirements
- [x] 1.4 Confirm `onboarding-setup` needs no change
- [x] 1.5 `openspec validate ui-redesign --strict`

## 2. Fix found while writing the delta

- [x] 2.1 Reproduce: a minimal app with Steno's scene setup (one `Window`, no `Settings` scene) shows that pressing a `SettingsLink` opens no window
- [x] 2.2 `AppModelWiringTests`: `showProviderSettings()` selects the Settings page and the AI Provider section; watch it fail to compile, then pass
- [x] 2.3 The provider banner's Open Settings calls `showProviderSettings()`
- [x] 2.4 Fault-inject: dropping the section change fails 2.2

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; `~/.steno/logs/summarization.jsonl` line count unchanged
- [x] 3.2 No U+2014 or U+2013 in any touched file
- [ ] 3.3 Commit by concern; update `STATUS.md` and `docs/ui-redesign/TASKS.md`
- [ ] 3.4 Installed-app review of the items snapshots cannot cover (see `docs/ui-redesign/TASKS.md`); in daily use since 2026-10-28, not confirmed item by item
- [ ] 3.5 Fast-forward `main`, archive on `main`, delete `feat/ui-redesign`
