# Tasks

## 1. Extract reusable status views

- [x] 1.1 In `CaptureStatusPill.swift`, extract the recording/label face into a reusable `CaptureStatusFace` view over the derived `CapturePillState`, leaving `CaptureDetailPopover` reusable over `AppModel`.
- [x] 1.2 Move the lifecycle triggers (`model.start()` on appear, `refreshAndResume()` on `didBecomeActive`) out of the pill and into `RootView`, which is always mounted.

## 2. Relocate the capture status

- [x] 2.1 Add a `NotesStatusHeader` presentation: pulsing icon + label while watching, meeting title + live elapsed timer while recording, opening the detail popover on click.
- [x] 2.2 Add a `CaptureToolbarIndicator` (compact pulsing dot, plus timer while recording) and place it in the window toolbar from `RootView` so the status is reachable on Settings too.
- [x] 2.3 Remove the sidebar `safeAreaInset` pill from `RootView`.
- [x] 2.4 Host `NotesStatusHeader` at the top of `NotesView` for both the empty and populated states.

## 3. Brand mark

- [x] 3.1 Add a `BrandMark` SwiftUI view drawing the speech-bubble-and-waveform from `Assets/AppIcon.svg`, sized and tinted to fit in-app.
- [x] 3.2 Use `BrandMark` in the Notes empty state (and, if it reads well, the status header).

## 4. Notes visual redesign

- [x] 4.1 Restyle `NoteRowView` as a card-style row: clearer title/metadata typography, a summary-state badge, and comfortable spacing.
- [x] 4.2 Refresh the section header and the empty state to match.

## 5. Tests and verification

- [x] 5.1 Keep the existing `CapturePillState` and `CaptureTiming` tests green; add any assertions needed for the extracted face's state mapping if it exposes new pure helpers.
- [x] 5.2 `swift build` and `swift test` green on the host.
- [x] 5.3 Rebuild and reinstall the bundle; visually verify the Notes header (watching + recording), the toolbar indicator on Settings, resume-on-activate, the redesigned list, and the brand mark.

## 6. Ship

- [x] 6.1 Sensitive-file check, then commit on the feature branch inside the git-ops container with a conventional message.
- [x] 6.2 Archive the change and update STATUS.md.
