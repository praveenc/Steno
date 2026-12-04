## 1. Reproduce

- [x] 1.1 The installed build on 2026-12-04: Settings showed 15 seconds while `capture-settings.json` said 30 until a Settings click at 09:53:50
- [x] 1.2 `CaptureSettingsFileSyncTests`: 300 random old and odd files decode on disk to what the model uses after launch; the owner's file becomes 15 on disk; fails on current code
- [x] 1.3 `SummarizationSettingsFileSyncTests`: a previous default model is written back; fails on current code

## 2. Fix

- [x] 2.1 Both models write the file on load when its bytes differ from the loaded settings' encoding; `encoded()` shared with `save`
- [x] 2.2 No write for a missing file or a file in sync; no write for a summarization file that does not decode
- [x] 2.3 Fault-inject 2.1 and 2.2 (no write-back, always rewrite, create a missing file, rewrite a damaged file) and confirm each is caught

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; `openspec validate sync-settings-file-on-load --strict`
- [x] 3.2 No U+2014 or U+2013 in any touched file
- [x] 3.3 Against the owner's real files with this build: capture (already rewritten at 09:53:50) and summarization would not be written; neither changes
- [x] 3.4 Commit on `fix/settings-file-in-sync`, merge to `main`, archive
