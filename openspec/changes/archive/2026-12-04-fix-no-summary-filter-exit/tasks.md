## 1. Reproduce

- [x] 1.1 Accessibility run against the installed build: No summary, then Meetings, then All Meetings in the sidebar; the title keeps "with no summary"
- [x] 1.2 `ListScopePropertyTests`: random sequences of Meetings, No summary, and sidebar choices end on the last choice's scope; fails to build against the current model (no scope exists)

## 2. Fix

- [x] 2.1 `NotesBrowserModel.ListScope`, `listScope`, `libraryWindowChanged()`; the sidebar binding calls it
- [x] 2.2 Stats strip: Meetings and No summary select a scope; the selected tile is tinted, outlined, and checked; no x
- [x] 2.3 Fault-inject 2.1 (sidebar keeps the filter, no summary shows all, empty weeks kept, recording listed) and confirm each is caught
- [x] 2.4 Snapshots `notes-scope-all` and `notes-scope-no-summary`, light and dark

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; `openspec validate fix-no-summary-filter-exit --strict`
- [x] 3.2 No U+2014 or U+2013 in any touched file
- [x] 3.3 Accessibility run against the installed fix (2026-12-04 09:50): No summary, then Meetings, back to 267 meetings in 3 of 3 rounds; No summary, then This Week, shows `This Week, 12 meetings`; No summary, then All Meetings, shows 267
- [x] 3.4 Commit on `fix/no-summary-filter`, merge to `main`, archive
