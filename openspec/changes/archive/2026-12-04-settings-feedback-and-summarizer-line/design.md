## Context

- `PulsingDot` set an `@State` flag in `onAppear` under a `.repeatForever` animation; the toolbar lays the capsule out as it appears, and that layout change ran inside the endless animation, so the dot replayed its first move.
- Both settings models already save on every change; neither told the view.
- `ProviderFamily.displayName` names the provider with its authentication ("Kiro CLI (local login)"); `ModelCatalog` has labels for curated models.

## Goals / Non-Goals

**Goals:**

- Every saved change is confirmed where the user is looking.
- One glance says what writes summaries.
- The live dot stays still.

**Non-Goals:**

- System notifications for settings, or a Save button.
- Changing how the AI Provider page works.

## Decisions

### "Saved" beside the section picker

One `SavedIndicator` on the app model, set by both settings models' `onSaved`, shown by a badge overlaid to the right of the segmented picker, so the picker stays centered and the mark is visible on every tab without scrolling.
Alternative: a mark in each section header.
Rejected: the AI Provider page's first section has no header, and the page scrolls.
The launch write-back calls `write()`, not `persist()`, so it saves without the mark.
The mark compares instants rather than an elapsed difference: `(t + 2) - t` can round below 2, which a property test caught.

### The summarizer in two places

`SummarizerLine` reads `SummarizationSettings`: in Settings as a labeled row under the mode, and in the capture detail popover, where the user checks capture status, as a full sentence.
Alternative: only on the AI Provider page.
Rejected: it is already there as editable controls; the point is to see it without going there.

### A clock-driven halo

`PulsingDot.halo(at:)` gives scale and opacity as a pure function of time, drawn in a `TimelineView(.animation)`; the view keeps no animated state and reserves the halo's full 14 point frame.
Alternative: wrap the old animation in `withAnimation` after a delay.
Rejected: any state-driven repeating animation can still capture an unrelated layout change.

## Risks / Trade-offs

- [The fix for the dot is not visible to a screenshot test] → The live check is the installed app; the tests pin the halo function and the absence of animated state.
