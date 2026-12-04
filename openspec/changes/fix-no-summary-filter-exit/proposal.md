## Why

With the No summary filter on, clicking the Meetings figure did nothing, and choosing All Meetings in the sidebar kept the filter too, so the list stayed on the meetings with no summary (reported 2026-12-04, and reproduced through Accessibility in the installed app).
The only way back was a small x inside the No summary tile, which is hard to see.
The Meetings tile looks like the No summary tile but was only a number.

## What Changes

- Meetings and No summary become one choice of which meetings the list shows, like a segmented control: the chosen tile is tinted, outlined, and carries a check; clicking either shows its meetings.
- Choosing a Library item in the sidebar shows every meeting in it.
- The small x and the filter glyph are gone; a selected tile shows a check.
- The stats figures still count the whole selection, so they hold still when the choice changes.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-browser`: Filter meetings with no summary becomes a Meetings or No summary choice, reset by a Library choice.

## Impact

- `Sources/StenoCore/Summarize/NotesBrowserModel.swift`: `ListScope`, `listScope`, `libraryWindowChanged()`.
- `Sources/StenoCore/Surfaces/NotesView.swift`: the scope pair in the stats strip; `StatTile` selects a scope instead of toggling.
- `Sources/StenoCore/RootView.swift`: a sidebar choice resets the scope.
- New `Tests/StenoTests/ListScopePropertyTests.swift`; two snapshots in `SnapshotTests.swift`.
