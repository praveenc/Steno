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

## Settings window

- [x] `Settings` scene with General, Summaries, Advanced tabs
- [x] Help text in section footers; radio group for the summary mode
- [x] Ellipsis on buttons that open a panel; trailing values aligned
- [x] Menu bar and Run Setup Again open the right window
- [x] Remove `Surface`, `AppModel.surface`, and `SettingsCommandButton`

## Onboarding

- [x] Step dots replace the progress bar and the "N of 5" label
- [x] Welcome and done steps as feature rows with tinted symbols

## Menu bar panel

- [x] One status card (state symbol, title, timer); brand mark removed from it
- [x] Stop Recording while recording

## Wrap-up

- [x] Update tests for the removed surface model
- [x] `Scripts/swift.sh build` and `Scripts/swift.sh test` pass
- [x] `after/` snapshot set reviewed in light and dark, including minimum size
- [ ] OpenSpec delta for `app-shell` and `visual-design` (Settings window, Library sidebar)
- [ ] Installed-app review (owner). Not covered by snapshots: active-window
      colors, the real Settings window chrome (toolbar tabs), the window title
      ("All Meetings"), popovers, and that no field is focused when Settings opens
