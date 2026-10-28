# UI redesign plan

Branch: `feat/ui-redesign`. Started 2026-10-28.

Scope is visual design and interaction only. Capture, summarization, storage, and
provider behavior are unchanged.

## Problems in the current UI

Found by snapshotting every surface in light and dark (`before/` set, see
"Verification" below).

1. Three stacked bars sit above the meeting list on Notes: the capture status
   header, a summarization status line that keeps showing the last run's result
   (for example "Transcript too short to summarize") indefinitely, and a count plus
   time-window bar. Content starts a third of the way down the window.
2. Every row carries an overflow `...` button and a full "Open Summary" or
   "Summarize" button, so a week of meetings is a column of identical buttons.
3. The summary-ready icon uses `Color.accentColor`, which ignores `.tint`, so it
   renders system blue rather than Steno purple.
4. Purple link text (`Use Steno's folder`) is about 3.9:1 on white in light mode,
   under the 4.5:1 floor.
5. The sidebar holds two items (Notes, Settings). Opening Settings replaces the
   sidebar with a "Back to Notes" rail, which no other Mac app does.
6. Settings help text sits in its own rows between controls, the summary mode uses
   a segmented control (a toolbar control, not a form control), and "Choose
   Vault..." uses three periods instead of an ellipsis.
7. The menu bar panel shows the brand mark and a state icon side by side, and has
   no way to stop a recording.
8. Onboarding shows a progress bar and a "3 of 5" label for the same fact.

## Design plan

**Feeling.** Calm. Steno works in the background, so the window is a quiet library
of meetings. Color appears only to carry state: red for recording, green for
watching, orange for attention, purple for summary-ready and the primary action.

**Archetype.** Menu bar extra, a sidebar window, and a standard Settings window.

**Information architecture.**

- Sidebar, section "Library": All Meetings, This Week, This Month, each with a
  count badge. These are the existing time windows, moved out of the segmented
  control. The selection is restored on relaunch.
- Detail: the meeting list, grouped by week, searchable from the toolbar. The
  window title names the selected library item and the subtitle shows the count.
- Settings window (Command-comma), three tabs: General (capture, notes storage),
  Summaries (mode, provider, model, credentials), Advanced (logs, setup).

**Toolbar.** A capture status capsule in the center (watching, not watching,
permission needed, or recording with the meeting title and a live timer; click for
details), Refresh on the trailing side, then search.

**Rows.** A date tile (weekday over day number), the title, and one quiet metadata
line (platform, time, duration). One trailing control: a purple "Summary" pill
that opens the note when one exists, otherwise a neutral "Summarize" button.
Double-click or Return runs the primary action; the context menu carries every
action. The overflow button is removed.

**Status banners.** Only states that need the user get a banner above the list:
Accessibility permission missing (with Grant Access) and a failed or unconfigured
summary. Progress shows on the row being summarized.

**Command map.**

| Action | Where | Shortcut |
|---|---|---|
| Settings | App menu, menu bar panel | Command-comma |
| Refresh list | Toolbar | Command-R |
| Open summary or summarize | Row control, double-click, context menu | Return |
| Re-summarize, Reveal Transcript | Context menu | |
| Show or hide sidebar | View menu | Control-Command-S |
| Stop recording | Status popover, menu bar panel | |

**Empty states.** No meetings: brand mark, one line on what happens next.
A time window with no meetings: says so and points at All Meetings. A search miss:
the standard search empty state with the query.

**Color.** `stenoBrand` becomes appearance-aware: a deeper purple in light mode
(about 5.6:1 on white) and a lighter one in dark mode (about 6.6:1 on the dark
window background). The brand mark keeps the literal icon colors.

## Decisions

- Settings moves to a native `Settings` scene (chosen by the owner on 2026-10-28).
  This supersedes the `app-shell` spec requirements "Primary navigation surfaces"
  and "Standard Settings keyboard shortcut" (in-window Settings). The OpenSpec
  specs need a delta before this branch merges; see TASKS.md.
- No in-app summary reader. Reading the note inside Steno (a detail column with
  the rendered Markdown) would be the next large UX gain, but it is a feature, not
  a visual change, and is left for a separate change.
- No per-row menu bar commands (Edit or a Meeting menu acting on the selection).
  The context menu and Return cover them; add a `focusedSceneValue` command menu
  if keyboard users ask.

## Verification

`Tests/StenoTests/SnapshotTests.swift` writes a PNG of every surface in light and
dark when `STENO_SNAPSHOT_DIR` is set:

```bash
STENO_SNAPSHOT_DIR=/tmp/steno-shots/after Scripts/swift.sh test --filter SnapshotTests
```

It hosts each view in an off-screen window and captures it from the window server,
so Liquid Glass renders. The test process is never the active app, so traffic
lights and sidebar selection draw in their inactive colors. Final review still
happens in the installed app.
