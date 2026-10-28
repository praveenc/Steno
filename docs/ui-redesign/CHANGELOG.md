# UI redesign changelog

Changes on `feat/ui-redesign`, newest first. Screenshots of key states, before and
after, are in `screenshots/`.

## 2026-10-28 (second review round)

### Changed

- Settings sections are General, AI Provider, and Advanced. The summary mode
  moved to General; AI Provider shows credentials as one row for providers that
  sign in on their own, and an API Key section only for providers that take a key.
- The Done button is gone. Any Library item or the gear returns to the list.
- Search is in the toolbar on both pages; typing on Settings shows the matching
  meetings.
- The stats strip is pinned above the list, with a soft tint and a tinted symbol
  per tile.

### Added

- The No summary tile is a toggle: it shows only meetings with no summary (with
  the Library item and search), outlines itself, and the subtitle says so. An
  empty result offers Show All Meetings.

## 2026-10-28 (review round)

Owner feedback on the installed first pass.

### Changed

- Settings is back inside the main window: a footer bar under the sidebar holds
  a gear that opens it, Command-comma and the menu bar panel select it, and Done
  or Escape returns to the list. A section picker switches General, Summaries,
  and Advanced. The separate Settings window is gone, and `Surface`,
  `AppModel.surface`, and `SettingsCommandButton` are back.
- Accessibility is asked for in one place in the window, the banner, with one
  Grant Access button. The status popover now only explains. Onboarding has the
  same single button.
- The banner and onboarding explain the stale-entry case: if Steno is already
  on in the list but blocked, remove it with the minus button and add it again.

### Added

- Quick Look for transcripts: a transcript button at the trailing edge of each
  row, Space on the selected row, and Quick Look Transcript in the context menu.
- A stats strip at the top of the list: meetings, total time, average length,
  and meetings with no summary, for the selected library item and search.

### Fixed

- Grant Access did nothing on a rebuilt (ad-hoc re-signed) install: macOS shows
  no prompt while a stale Accessibility entry exists. It now also opens the
  Accessibility pane. The menu bar panel's grant item does the same.

## 2026-10-28

### Changed

- The sidebar is now the Library: All Meetings, This Week, and This Month, each
  with a meeting count. It replaces the time-window segmented control and the
  Notes and Settings sidebar items. The selection is restored on relaunch.
- Settings is a standard Settings window (Command-comma, the app menu, or the menu
  bar panel) with General, Summaries, and Advanced tabs, each sized to its content.
  The in-window Settings page and its "Back to Notes" rail are gone.
- Capture status moved from a header band into a capsule centered in the toolbar:
  a live dot and "Watching for meetings", or a pulsing record symbol, the meeting
  title, and a running timer while recording. Clicking it opens the detail popover.
- The window title names the selected library item and the subtitle shows the
  meeting count, replacing the count bar above the list.
- Meeting rows: a date tile (weekday over day, shown once per day), the title,
  and one metadata line (platform, time, length). One trailing control: a purple
  Summary pill when a note exists, a Summarize button when not, a spinner while
  summarizing. The overflow button is gone; the context menu has every action.
- The list is selectable: Return or a double-click opens the summary or starts
  one. Refresh is Command-R.
- Week headers are one line: the label, its date range and week number, and the
  week's count.
- Banners appear above the list only when the user is needed: Accessibility
  permission missing (Grant Access, Open System Settings) and a failed or
  unconfigured summary (dismissible). The last run's result no longer stays on
  screen.
- Settings forms: help text moved into section footers, the summary mode is a
  radio group, notes location and editor are menus showing the current choice,
  the read-only provider rows are reduced to Endpoint and Reasoning, and buttons
  that open a panel end in an ellipsis.
- Settings and the setup sheet open with no text field focused.
- Onboarding: step dots replace the progress bar and the "N of 5" label; the
  welcome step lists features as tinted symbol rows; the permission and done
  steps use status cards.
- Menu bar panel: one status card (state symbol, title, timer) in place of the
  brand mark plus a second icon, and Stop Recording while a meeting is recorded.
- The capture detail popover leads with the same status card and gives Stop
  Recording a symbol.

### Fixed

- The summary-ready color rendered system blue (`Color.accentColor` ignores
  `.tint`); it now uses the Steno tint.
- Purple accent text was 3.9:1 on white in light mode. `stenoBrand` is now
  appearance-aware (about 5.6:1 light, 6.6:1 dark); the brand mark keeps the icon's
  literal colors.
- At narrow widths a long meeting title squeezed the trailing button until its
  text wrapped vertically.

### Removed

- `Surface`, `AppModel.surface`, `SettingsCommandButton`, `NotesStatusHeader`,
  `CaptureToolbarIndicator`, and `CapturePillState.headerTintOpacity`.

### Added

- `SnapshotTests`: with `STENO_SNAPSHOT_DIR` set, writes light and dark PNGs of
  every surface and state from real off-screen windows (Liquid Glass included).
