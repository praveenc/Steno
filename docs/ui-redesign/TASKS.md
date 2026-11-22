# UI redesign tasks

## Setup

- [x] Create `feat/ui-redesign`
- [x] Snapshot harness (`SnapshotTests`, env-gated) and the `before/` set
- [x] Plan (PLAN.md)

## Color

- [x] Appearance-aware `stenoBrand`; literal plate colors for the brand mark
- [x] Summary state uses the tint, not `Color.accentColor`

## Shell and navigation

- [x] Sidebar becomes the Library (All Meetings, This Week, This Month) with counts
- [x] Selected library item restored on relaunch (`@SceneStorage`)
- [x] Window title names the selection; subtitle shows the meeting count
- [x] Capture status capsule in the toolbar with the detail popover
- [x] Remove the Notes status header, the toolbar indicator, and the time-window bar
- [x] Banners only for missing permission and failed or unconfigured summaries
- [x] Refresh bound to Command-R

## Meeting rows

- [x] Date tile, title, one metadata line
- [x] One trailing control (Summary pill or Summarize), spinner while summarizing
- [x] Selectable list: Return and double-click run the primary action
- [x] Context menu with every action; overflow button removed
- [x] Single-line week headers

## Settings

- [x] General, Summaries, Advanced sections (first pass as a Settings window; moved back in-window in review)
- [x] Help text in section footers; radio group for the summary mode
- [x] Ellipsis on buttons that open a panel; trailing values aligned
- [x] Menu bar and Run Setup Again open the right window
- [x] `Surface`, `AppModel.surface`, and `SettingsCommandButton` kept (restored in review)

## Onboarding

- [x] Step dots replace the progress bar and the "N of 5" label
- [x] Welcome and done steps as feature rows with tinted symbols

## Menu bar panel

- [x] One status card (state symbol, title, timer); brand mark removed from it
- [x] Stop Recording while recording

## Review round (owner feedback, 2026-10-28)

- [x] Sidebar footer bar with a Settings gear
- [x] Grant Access opens the Accessibility pane when the prompt cannot show
- [x] One in-window place asks for access (banner); popover explains only
- [x] Settings back in the main window; Done and Escape return to the list
- [x] Quick Look transcript (row button, Space, context menu)
- [x] Stats strip (meetings, total time, average, no summary)

## Second review round (2026-10-28)

- [x] Remove Done; Library items and the gear return to the list
- [x] AI Provider tab; summary mode in General
- [x] Window-wide search (also fills the toolbar's trailing edge)
- [x] Tinted stat tiles; No summary toggles a filter

## Wrap-up

- [x] Update tests for the removed surface model
- [x] `Scripts/swift.sh build` and `Scripts/swift.sh test` pass
- [x] `after/` snapshot set reviewed in light and dark, including minimum size
- [x] OpenSpec delta: change `ui-redesign` (app-shell, notes-browser, meeting-capture, summarization-settings, visual-design); it also fixed the provider banner's Open Settings, which did nothing
- [ ] Installed-app review (owner). Not covered by snapshots: active-window
      colors, popovers, Quick Look, Grant Access opening the Accessibility
      pane, and that no field is focused when Settings opens. In daily use
      since 2026-10-28; merged at the owner's request on 2026-11-21 without
      confirming each item
