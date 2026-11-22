## Why

The UI redesign on `feat/ui-redesign` (built 2026-10-28, installed and in daily use since) changed every surface, but the specs still describe the shell it replaced.
They require a Notes and Settings sidebar, a capture status header on Notes, a segmented time-window picker, a stat line, a summarization status bar that shows every outcome, a Settings category rail with a Back to Notes action, and a grant control in the status popover.
None of those exist any more, so the redesign cannot land on `main` with the specs describing it truthfully.

Writing the delta turned up one defect: the "Summaries need a provider" banner's Open Settings button is a `SettingsLink`, which opens a Settings scene.
Steno has no Settings scene (Settings is a page in the main window), so the button does nothing; a minimal app with Steno's scene setup confirmed that pressing it opens no window.

## What Changes

- The specs describe the redesigned shell: a Library sidebar (All Meetings, This Week, This Month, with counts) that replaces the time-window picker, a Settings button in a sidebar footer, Settings as a page in the main window with a General, AI Provider, and Advanced section picker, and a capture status capsule in the toolbar on every page.
- The Notes surface: a window-wide search in the toolbar, a stats strip (meetings, total time, average length, no summary) whose No summary tile filters the list, the meeting count in the window subtitle, Quick Look for transcripts, one trailing control per row with Return and double-click, and every action in the context menu.
- Summarization feedback: progress on the row being summarized, banners only for a failed or unconfigured summary, and no status bar left behind by a finished run.
- Accessibility: the banner above the list and the menu bar panel hold the grant control, Grant Access also opens the Accessibility pane, and the status popover only explains.
- The menu bar panel offers Stop Recording while a meeting records.
- The Steno purple adapts to the appearance to stay above 4.5:1 contrast in light and dark.
- Fix: the provider banner's Open Settings shows the AI Provider section of the in-window Settings page.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `app-shell`: launch, navigation, the menu bar panel, shell presentation, and shared status presentation describe the Library sidebar, the footer Settings button, the toolbar capsule, and Stop Recording.
- `notes-browser`: transcript preview, summarization feedback, search, the time-window filter, counts, row actions, section structure, empty states, and activity feedback describe the redesigned list; a no-summary filter is added.
- `meeting-capture`: Accessibility authorization and the persistent capture status indicator describe the banner, the toolbar capsule, and its popover.
- `summarization-settings`: Readable Settings composition describes the in-window page with a section picker instead of a category rail.
- `visual-design`: an accent contrast requirement is added.

## Impact

- The redesign code is already on `feat/ui-redesign` (`RootView.swift`, `Surfaces/*.swift`, `AppModel.swift`, `CaptureEngine.swift`, `NotesBrowserModel.swift`, tests); its plan, task list, and changelog are in `docs/ui-redesign/`.
- This change adds the delta specs and a one-line fix in `Sources/StenoCore/Surfaces/NotesView.swift`.
- `onboarding-setup` was checked and needs no change: the step dots still show progress through five steps, and Grant Access still opens the Accessibility pane.
