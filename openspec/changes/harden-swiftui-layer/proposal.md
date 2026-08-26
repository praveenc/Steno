## Why

A full review of the SwiftUI layer (about 2,400 lines across 11 files) found one user-facing bug, two main-actor file-scan paths that grow without bound as a user's archive grows, and a set of correctness hazards and duplications that make the view layer harder to change safely than it needs to be.
The bug is reachable today: with the main window closed, the app stays alive through the menu bar item, and pressing Command+, appears to do nothing because the Settings command only mutates state in a window that is not on screen.

## What Changes

- Fix Command+, so it reopens and focuses the main window before selecting Settings, matching what the menu bar's Settings action already does.
- Move the Notes list refresh off the main actor. It currently reads and parses every note file and, for transcripts without a sidecar duration, every transcript body, synchronously on the main thread, on every appear, save, and completed summary.
- Remove the duplicate Notes refresh that runs for a single completed summary (once in `NotesBrowserModel.summarize`, again from the shell's status observer).
- Replace `RootView`'s `@State`-stored injected model with a plain `let`, removing the passed-value-as-state hazard and the custom initializer that exists only to feed it.
- Derive the capture status once on `AppModel` and have all four presentations read it, instead of each re-deriving it from three engine properties.
- Consolidate the three duplicate capture-status layouts into the one shared view (`CaptureStatusFace`) that was built for the purpose and then left unused.
- Evaluate the Notes section tree once per render pass with a single `now`, instead of three times with three different instants.
- Make the Notes row a combined accessibility element so its custom actions are reachable by VoiceOver.
- **BREAKING** (spec-level only, no user-visible loss): remove the `SurfacePlaceholder` requirement from `app-shell`. Both surfaces have shipped real content, so the placeholder requirement describes code that no longer runs and cannot be satisfied.
- Delete verified-unreferenced code: `SurfacePlaceholder`, `MenuBarView.menuBarSymbol`, `NoteSection.interval`, `NotesBrowserModel.generatedTitle` (both overloads), `CaptureEngine.stopCapture`, and `BrandMark.filled`.
- Modernize three soft-deprecated or superseded API usages: `NSApplication.activate(ignoringOtherApps:)`, the `didBecomeActiveNotification` publishers, and the hand-rolled per-second `TimelineView` elapsed timers.
- Extract the logic duplicated between Settings and Onboarding (key-source row, provider binding, vault picker) and lift `SettingsView`'s untested model-picker rules into a testable value type.
- Add the missing test for `CaptureTiming.elapsed` and tests for the newly extracted picker logic.

## Capabilities

### New Capabilities

None. This change adds no new behavior.

### Modified Capabilities

- `app-shell`: the Command+, requirement gains the window-reopen guarantee, and the labeled-placeholder requirement is removed as obsolete.
- `notes-browser`: the list refresh gains a requirement that it not block the interface.

The Notes row accessibility fix needs no spec change. The existing `notes-browser` requirement "Contextual meeting actions" already requires that every action available to a pointer user stays discoverable and operable by keyboard and VoiceOver; the current grouping omission means the code does not satisfy that requirement, so this is a bug fix against a spec that is already correct.

## Impact

Affected source, all within the view and view-model layer:

- `Sources/Steno/StenoApp.swift`: Settings command.
- `Sources/StenoCore/RootView.swift`: model ownership, activation observer, duplicate refresh.
- `Sources/StenoCore/AppModel.swift`: shared derived capture state.
- `Sources/StenoCore/SurfacePlaceholder.swift`: deleted.
- `Sources/StenoCore/Surfaces/CaptureStatusPill.swift`: status layout consolidation, timer modernization.
- `Sources/StenoCore/Surfaces/MenuBarView.swift`: status layout reuse, activation API, dead property.
- `Sources/StenoCore/Surfaces/NotesView.swift`: single section evaluation, accessibility grouping.
- `Sources/StenoCore/Surfaces/SettingsView.swift`: initializer removal, extracted shared views, lifted picker logic.
- `Sources/StenoCore/Surfaces/OnboardingView.swift`: shared extractions, activation observer removal.
- `Sources/StenoCore/Surfaces/BrandMark.swift`: unused parameter.
- `Sources/StenoCore/Summarize/NotesBrowserModel.swift`: off-main-actor scan, dead code.
- `Sources/StenoCore/Capture/CaptureEngine.swift`: dead method.

No dependency, data format, file layout, or provider change. Transcript files, note files, sidecars, and all settings files are untouched, so no migration is needed.

Out of scope, deliberately: the Accessibility tree walk on the 1.5-second capture tick. It is a main-actor synchronous walk to depth 10-12 over a live app's window tree, and it is the one place where a slow external app could hitch the interface. Any change there is invasive (a dedicated executor owning the non-`Sendable` `AXUIElement` values), so it needs an Instruments trace of a live meeting first. Tracked as its own follow-up rather than guessed at here.
