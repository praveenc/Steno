## Context

The SwiftUI layer is about 2,400 lines across 11 files, on macOS 26 with Swift 6.1 strict concurrency.
It is in good shape structurally: `@Observable` models are `@MainActor`, business logic lives in models outside views, and derived presentation state like `CapturePillState` is already a pure, unit-tested function.

A full read of that layer surfaced four categories of problem, in descending order of user impact:

1. One reachable bug. Command+, mutates `AppModel.surface` and nothing else, so with the main window closed (the app stays alive through `MenuBarExtra`) the shortcut appears dead.
2. Unbounded main-actor work. `NotesBrowserModel.refresh()` is `@MainActor` and synchronous, and per call reads and parses every note file plus, for any transcript lacking a persisted duration, the full transcript body. Called on appear, on every transcript save, and on every completed summary. Today's archives are small, so the cost is invisible now and grows with use.
3. Correctness hazards that are currently latent. `RootView` stores an injected model in `@State`; `NotesView` evaluates its section tree three times per render with three different `now` values; `NoteRowView`'s custom accessibility actions are attached to a non-element container.
4. Duplication and dead code. The capture status is derived at four sites and laid out at three; seven symbols are unreferenced anywhere in `Sources` or `Tests`.

The constraint that shapes several decisions: the whole app is single-window, single-process, and every model is `@MainActor`.
There is exactly one `AppModel` for the process lifetime.
That is why some hazards are latent rather than live, and it is why the fixes can be small.

## Goals / Non-Goals

**Goals:**

- Command+, works from every state, including with no window on screen.
- The Notes refresh cost is off the main actor, so it cannot hitch the window regardless of archive size.
- Remove the latent correctness hazards, in each case by adopting the shape the rest of the codebase already uses.
- One derived capture state and one status layout, so the four presentations cannot drift.
- Delete the dead code rather than carrying it.
- The build stays warning-free and all 365 existing tests keep passing, with new tests for the logic this change lifts out of views.

**Non-Goals:**

- The Accessibility tree walk on the capture tick. It is a main-actor synchronous walk to depth 10-12 over a live app's window tree every 1.5 seconds. It is the one place a slow external app could hitch the interface, but fixing it means giving the non-`Sendable` `AXUIElement` values a dedicated executor, which is a real architectural change. It needs an Instruments trace of a live meeting first, so it becomes its own change.
- Previews. Worth having, but they need an `AppModel` preview factory and a way to seed `NotesBrowserModel.entries`, which is additive work rather than hardening. Deferred so this change stays reviewable.
- Any visual redesign. Consolidating the three status layouts must be pixel-identical; this change alters structure, not appearance.
- Any change to file formats, data locations, settings, or the summarization pipeline.

## Decisions

### Command+, opens the window through a small view, not through AppKit

`@Environment` is unavailable in an `App` struct, so the Settings command cannot read `openWindow` directly.
Three options: reach for AppKit directly (`NSApp.windows.first?.makeKeyAndOrderFront`), hold an escaping closure on the model, or extract the command's content into a tiny `View` that can hold `@Environment(\.openWindow)`.

Take the third. `CommandGroup`'s content is a `ViewBuilder`, so a private `SettingsCommandButton` view is the native shape, and it lets the command run the exact same three lines `MenuBarView.openMainWindow()` already runs.
AppKit's `makeKeyAndOrderFront` is rejected because it cannot recreate a window the user has closed; that is precisely why `MenuBarView` already uses `openWindow` and says so in a comment.

The three lines (`openWindow`, then activate) move to one shared place so the menu bar and the menu command cannot diverge.

### The Notes scan moves to a nonisolated static that returns a value

The scan is already nearly pure: `SummaryStore.index` and `MeetingContext.fromTranscript` both take an injected `FileManager` and touch no actor state.
So the change is to lift the body of `refresh()` into a `nonisolated static func scan(...)` returning both the note index and the built entries, call it from a detached task, and assign both results on the main actor when it returns.

Considered and rejected: making `NotesBrowserModel` an actor (it is read directly from view bodies, so it must stay `@MainActor`); caching note contents across refreshes (a real optimization, but it needs invalidation, and correctness-first says get it off the main thread before making it clever); and `Task { }` without `detached` (that inherits the main actor, so it would await without moving the work).

`refresh()` becomes `async`. Its callers are already in async or task contexts, except the two `onAppear` sites, which become `.task`.

Because the scan now returns index and entries as one value, the two cannot come from different passes. That is a small correctness gain over the current code, where they are assigned separately.

### The duplicate refresh is resolved by removing the shell's, not the model's

A completed summary currently refreshes twice: `NotesBrowserModel.summarize` refreshes after awaiting, and `RootView.onChange(of: model.summarizer.status)` refreshes on `.done`.

Keep the model's and delete the shell's `.done` refresh? No: the shell's observer is the one that catches summaries the Notes surface did not start (automatic on session end, and backfill), and the `notes-browser` spec requires exactly that.
So keep the shell's observer and remove the redundant refresh inside `summarize`, since the shell's observer already covers the completion of any run, including the ones `summarize` starts.

### `RootView` takes a plain `let`

`@Observable` tracks reads during body evaluation; it does not need a `DynamicProperty` wrapper.
A plain `let` observes changes identically and removes the passed-value-as-`@State` hazard, which is what `NotesView`, `MenuBarView`, and both status indicators already do.
The custom initializer exists only to feed the state box, so it goes too.

The `model: AppModel = AppModel()` default also goes. A public initializer whose default silently builds a production model (real transcripts directory, keychain, onboarding state from disk) is a trap; callers that want a model should pass one.

### `AppModel` exposes the derived capture state once

Add `var captureState: CapturePillState`, computed from the engine, and have `menuBarSymbol`, `NotesStatusHeader`, `CaptureToolbarIndicator`, and `MenuBarView` all read it.
This is where the derivation belongs: `AppModel` already owns the engine, and it already had to expose `menuBarSymbol` for the same reason.

Observation still works correctly: the computed property reads `engine.phase`, `engine.isPolling`, and `engine.activeSession` during the caller's body evaluation, so each view's dependencies are exactly what they are today.

### `CaptureStatusFace` becomes the one status layout

`NotesStatusHeader.statusText` and `MenuBarView.statusText` are the same switch with the same fonts and spacing, and `CaptureStatusFace` is a third copy that is already unreferenced.
Rather than delete the orphan, give it the two things its callers need (a prominence for the label font, and the glyph) and use it in both places.
Nothing may change visually, so the shared view has to reproduce the current fonts exactly: `.callout.weight(.semibold)` over `.caption.monospacedDigit()` in both, with the Notes header's "Recording • " prefix retained.

Alternative considered: delete `CaptureStatusFace` and keep the two copies. Rejected because the spec now requires the presentations not to disagree, and two hand-maintained copies of the same switch is how they would.

### Elapsed timers move to `Text(timerInterval:)`

Five `TimelineView(.periodic(from:by: 1))` timers re-evaluate their enclosing body every second.
`Text(timerInterval:countsDown:showsHours:)` is driven by the system without body re-evaluation, which matters most in the toolbar indicator and Notes header, whose bodies read engine observables.

Two of the five interpolate the timer into a string (`"Recording • \(elapsed)"`). Those become an `HStack` of a literal `Text` and a timer `Text`, since interpolating a timer into a string would defeat the purpose.

`Text(timerInterval:)` counts up from the range start with `countsDown: false`, and it formats as `m:ss` / `h:mm:ss`, whereas `CaptureTiming.elapsed` pads to `mm:ss`.
That is a visible one-character difference on short meetings. Given that "nothing may change visually" is a goal here, keep `CaptureTiming.elapsed` and its `TimelineView` where the padded format is on screen, and only adopt `Text(timerInterval:)` if a check confirms the format matches. Decide during implementation, with the format check as the gate; if it does not match, this item is dropped and `CaptureTiming` keeps its (now tested) formatter. Dropping it costs nothing that the other items do not already deliver.

### The picker rules move into a value type

`SettingsView.showsCustomModelField` and `modelSelectionBinding` encode real rules (custom mode is sticky; an unlisted active model implies custom; picking a listed model commits immediately while picking Custom does not) with zero tests, because they live in a `View`.

Lift them into a small `ModelPickerState` value type in the model layer, matching how `CapturePillState` is already handled, and test the rules directly.

### Dead code is deleted, not deprecated

Seven symbols are unreferenced across `Sources` and `Tests`: `SurfacePlaceholder`, `CaptureStatusFace`'s `showsRecordingDetail` flag, `MenuBarView.menuBarSymbol`, `NoteSection.interval`, `NotesBrowserModel.generatedTitle` (both overloads), `CaptureEngine.stopCapture`, and `BrandMark.filled`.
This is a private application, not a published library, so there is no external contract to keep. Deletion is reversible through git.

Two need care. `generatedTitle`'s overloads have tests, but both forward to `NoteFile.title(fromMarkdown:)`, so the tests move to target `NoteFile` directly rather than being deleted, keeping the coverage.
`stopCapture` likewise has a test; both go, since `finishCurrentSession` is the method the UI actually uses and it has its own coverage.

## Risks / Trade-offs

**`refresh()` becoming `async` changes ordering, and a stale scan could overwrite a fresh one** → Two rapid refreshes could land out of order, showing older results. Mitigate by keeping the assignment on the main actor and letting the later assignment win, which is the current behavior; if it proves visible, a generation counter is the next step. Low risk in practice: refreshes are triggered by discrete user or pipeline events, not continuously.

**A detached scan reads the directories while the pipeline writes a note** → Already true today, since the pipeline is async and the scan is not transactional. The scan tolerates it: an unreadable or half-written note is skipped by `SummaryStore.index`, and the next refresh picks it up. No new risk, but worth stating since the window widens slightly.

**Consolidating three status layouts into one could change appearance** → This is the highest-risk item, because it is the one change with no test that can catch a regression. Mitigate by verifying each of the four presentations in the installed app bundle against the current build before and after, at each of the four capture states.

**Deleting `SurfacePlaceholder` removes a spec requirement** → Handled as an explicit REMOVED requirement with a reason and migration note, rather than a silent deletion. No user-facing behavior is lost because no code path could reach a placeholder.

**Accessibility grouping on the Notes row changes VoiceOver navigation** → Making the row a combined element means VoiceOver reads the row as one item instead of navigating its children. That is the intent and it is what makes the three custom actions reachable, but it changes the experience. Verify with VoiceOver on the installed bundle, not by reading modifier semantics.

**Scope: this change touches 12 files at once** → Mitigate by ordering the work so each step builds and tests green independently, starting with the user-facing bug and ending with the cosmetic cleanups, so the change can be cut short at any point and still be coherent.

## Migration Plan

None required. No data format, file location, settings schema, or provider protocol changes, so transcripts, notes, sidecars, and all settings files carry over untouched, and rollback is a revert.

Verification runs on the host, not the container: `swift build` for warnings, `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` for the suite, then `Scripts/bundle.sh` and a manual pass over the installed bundle for the three items no test covers (status layout appearance, VoiceOver row navigation, and Command+, with the window closed).

## Open Questions

- Does `Text(timerInterval:)` reproduce the current zero-padded `mm:ss` exactly? If not, that one item is dropped and `CaptureTiming.elapsed` stays. Resolved during implementation by inspection, gated on the format matching.
- Is the AX tree walk on the capture tick actually expensive? Not answered here by design; it needs a trace of a live meeting and becomes its own change.
