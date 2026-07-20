## Context

Two facts shape the design:

1. Capture already runs above the surfaces and self-heals:
   `AppModel.refreshAndResume()` re-checks permission on launch and on
   `NSApplication.didBecomeActiveNotification`. So onboarding does not need to
   own permission recovery; it only needs to reflect state and nudge the user to
   System Settings.
2. Every user-facing setting the flow needs already exists in
   `SummarizationSettingsModel` (mode, provider, Keychain key) and
   `CaptureSettingsModel` (watch on launch). Onboarding is a guided front-end
   over those models, not a second source of truth.

## Goals

- A fresh install has a short guided path: grant Accessibility, pick summaries
  and provider, done.
- Reinstalls that drop the Accessibility grant are recoverable in-app.
- No duplication of settings state; the flow writes through the existing models.

## Decisions

### Present as a sheet over RootView, gated by a persisted marker
`RootView` presents a `.sheet(isPresented:)` driven by
`OnboardingModel.isSetupNeeded`, which reads a persisted
`OnboardingState.setupCompleted` (default false) from `onboarding.json` in
Application Support/Steno, following the same lenient-decode contract as
`CaptureSettings`. A sheet keeps the shell intact: the main window still opens
with Notes selected (app-shell is unchanged), the flow overlays it, and
dismissing returns to Notes. A full-screen replacement view was rejected as
heavier and harder to test in isolation.

### Steps: welcome, Accessibility, summaries, done
`OnboardingStep` is a small enum navigated by Next and Back. The Accessibility
step reads `engine.phase` (already `@Observable`) so it reflects a grant the
moment `refreshAndResume()` runs on app activation; it offers Open System
Settings and lets the user continue regardless, because always-on-watching
resumes when the grant lands. The summaries step embeds the existing mode
picker, provider picker, and Keychain key field bound to
`SummarizationSettingsModel`, so there is exactly one code path for these
settings.

### Completion and re-entry
Finish sets `setupCompleted = true`, persists, and dismisses. Settings gains a
Run setup again button that flips the model back to presented and re-checks
permission via `refreshAndResume()`, which is the in-app recovery for a
reinstall that dropped the grant. Re-running does not wipe existing settings; it
walks the same steps with current values pre-filled.

### OnboardingModel owns navigation and completion only
The model tracks the current step and the completion marker and exposes
`isSetupNeeded`, `advance()`, `back()`, `finish()`, and `presentAgain()`. It
does not hold copies of provider or capture settings; those stay in their own
models, injected into the view. This keeps the model unit testable with a
temporary settings URL and no view.

## Alternatives considered

- Bake onboarding into Settings as an expandable checklist. Rejected: it does
  not interrupt a fresh launch, so a new user can still miss the Accessibility
  grant.
- Add rich endpoint and model editing in setup (the deferred provider UI).
  Rejected for this slice: provider selection plus a key covers the first-run
  need to get a first summary working; free-form endpoint and model editing adds
  validation and model-list surface area that is not required here. Left
  deferred.

## Risks

- The setup sheet overlays the main window on first run. This does not conflict
  with app-shell's cold-launch requirement: Notes is still the selected surface
  and the sheet is modal content over it, so no app-shell requirement changes.
- If the completion marker cannot be written, setup would re-present on the next
  launch. Acceptable and safe: it only repeats a short, idempotent flow, and
  finishing again re-persists.

## Migration

No data migration. A new `onboarding.json` marker is created on first finish.
Existing settings and transcripts are untouched. An existing install without the
marker will see the flow once, which doubles as a one-time confirmation of
provider and permission and can be dismissed with Finish.
