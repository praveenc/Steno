## Context

The redesign's own decisions (Settings in the window, no Done button, window-wide search, one place that asks for Accessibility, Quick Look, the stats strip, no in-app summary reader) are recorded with the owner's review rounds in `docs/ui-redesign/PLAN.md`.
This design covers only the decisions made while writing the spec delta.

## Goals / Non-Goals

**Goals:**

- Every requirement the redesign contradicts is rewritten to describe the shipped behavior, in full, so archiving loses nothing.
- The one defect found while writing them is fixed.

**Non-Goals:**

- Renaming "Notes surface" in requirements whose behavior did not change.
- New behavior beyond the redesign.

## Decisions

### Keep "Notes surface" as the name of the meeting list

The sidebar no longer has a "Notes" item, but the page is still `Surface.notes` in code, and a dozen unchanged requirements use the term.
The app-shell delta defines it once as the meeting list; only requirements whose behavior changed are modified.
Alternative: rename it everywhere.
Rejected: it rewrites requirements without changing behavior and makes the delta harder to review.

### Open Settings selects the in-window page

The banner's button sets the page to Settings and the section to AI Provider, the same two values the sidebar button, Command-comma, and the menu bar panel set.
`SettingsLink` would need a `Settings` scene; adding one would bring back the separate Settings window the owner rejected in the first review round.

### Modify, rather than remove, overlapping Notes requirements

"Summarization status and progress in Notes" and "Integrated Notes activity feedback" overlap.
Both are modified: the first says what each outcome shows, the second where it shows.
Removing one would need a migration note for a requirement that still holds in part.

## Risks / Trade-offs

- [The installed build predates the banner fix] → The banner only appears when no provider is configured; the user's kiro-cli provider is configured. The next install carries the fix.
- [Five installed-app checks from the redesign task list were not confirmed one by one] → The owner has used the build since 2026-10-28 and asked to merge; the checks are listed in `tasks.md` as not confirmed.
