## 1. Fix the Settings shortcut

- [x] 1.1 Extract the `openWindow` plus activate sequence from `MenuBarView.openMainWindow()` into one shared main-actor helper both call sites can use.
- [x] 1.2 Replace the `CommandGroup(replacing: .appSettings)` inline `Button` in `StenoApp` with a small private `View` that holds `@Environment(\.openWindow)`, sets `model.surface = .settings`, then opens and activates the main window.
- [x] 1.3 Build and confirm no warnings.

## 2. Move the Notes refresh off the main actor

- [x] 2.1 Lift the body of `NotesBrowserModel.refresh()` into a `nonisolated static func scan(...)`. The model's injectable `FileManager` was removed rather than threaded through: `FileManager` is not `Sendable`, so capturing the stored instance in a detached task is a real data race, and nothing injected a non-default instance.
- [x] 2.2 Make `refresh()` async: run the scan in a detached task, then assign the index and entries together on the main actor.
- [x] 2.3 Update callers: `NotesView`'s `onAppear` becomes `.task`, the Refresh toolbar button awaits in a `Task`, and `AppModel.handleTranscriptSaved` and the shell's status observer await the new signature.
- [x] 2.4 Remove the now-redundant `refresh()` inside `NotesBrowserModel.summarize`, keeping the shell's `.done` observer as the single refresh trigger.
- [x] 2.5 Run the suite and confirm the notes-browser tests still pass against the async signature.

## 3. Remove the state hazards

- [x] 3.1 Change `RootView`'s `@State private var model` to `let model: AppModel` and delete the custom initializer and its production-model default.
- [x] 3.2 Bind the Notes section tree once per body evaluation with a single `now`, and derive the empty check, the list, and the stat line from that one value.
- [x] 3.3 Add `.accessibilityElement(children: .combine)` to `NoteRowView` so its three custom actions attach to a real element, and drop any custom action that merely duplicates a control the combined element already exposes.
- [x] 3.4 Delete `SettingsView`'s custom initializer by making `category` a non-private `@Binding`.
- [x] 3.5 Build and run the suite.

## 4. Consolidate the capture status

- [x] 4.1 Add `var captureState: CapturePillState` to `AppModel` and reduce `menuBarSymbol` to reading it.
- [x] 4.2 Point `NotesStatusHeader`, `CaptureToolbarIndicator`, and `MenuBarView` at `model.captureState`, deleting their three private `state` derivations.
- [x] 4.3 Give `CaptureStatusFace` the prominence and glyph options its callers need, and use it for both the Notes header and the menu bar status line, reproducing the current fonts and spacing exactly.
- [x] 4.4 Delete the `showsRecordingDetail` flag if the consolidated view no longer needs it.
- [x] 4.5 Build, run the suite, then bundle and compare all four presentations against the previous build at each of the four capture states.

## 5. Modernize the remaining APIs

- [x] 5.1 Replace `NSApplication.shared.activate(ignoringOtherApps: true)` with the macOS 14+ parameterless `activate()`.
- [x] 5.2 Replace `RootView`'s `didBecomeActiveNotification` publisher with `.onChange(of: appearsActive)`, and delete the duplicate observer in `OnboardingView` (the shell stays mounted behind the sheet, so it already covers activation).
- [x] 5.3 Checked: `Text(timerInterval:)` renders unpadded minutes (`0:05`) against `CaptureTiming.elapsed`'s `00:05`. Per the design's gate, not adopted; the formatter stays and is now tested.
- [x] 5.4 Build and confirm no warnings.

## 6. Extract the duplication and lift the untested logic

- [x] 6.1 Extract the five-case key-source row, the provider binding, and the vault `NSOpenPanel` setup into one shared place used by both `SettingsView` and `OnboardingView`.
- [x] 6.2 Extract `OnboardingView`'s `summariesStep` and `vaultStep` into their own small views so each takes the model instead of building a `@Bindable` inside a computed property.
- [x] 6.3 Lift `showsCustomModelField` and `modelSelectionBinding` into a testable `ModelPickerState` value type in the model layer and have `SettingsView` drive it.
- [x] 6.4 Redraw `BrandMark` as a `Shape` so it needs neither `GeometryReader` nor `Canvas`, and drop the unused `filled` parameter.
- [x] 6.5 Move the hard-coded brand purple into one `Color` extension used by both `StenoApp` and `BrandMark`.
- [x] 6.6 Build and run the suite.

## 7. Delete the dead code

- [x] 7.1 Delete `Sources/StenoCore/SurfacePlaceholder.swift`.
- [x] 7.2 Delete `MenuBarView.menuBarSymbol` and `NoteSection.interval`.
- [x] 7.3 Delete both `NotesBrowserModel.generatedTitle` overloads, retargeting their existing tests at `NoteFile.title(fromMarkdown:)` so the coverage is kept.
- [x] 7.4 Delete `CaptureEngine.stopCapture()` and its test, leaving `finishCurrentSession()` as the only session-ending control.
- [x] 7.5 Build and confirm nothing referenced any of it.

## 8. Add the missing tests

- [x] 8.1 Test `CaptureTiming.elapsed` across under a minute, over a minute, exactly an hour, and past an hour.
- [x] 8.2 Test `ModelPickerState`: custom mode is sticky, an unlisted active model reads as custom, selecting a listed model commits, and selecting Custom does not change the model.
- [x] 8.3 Confirm the suite passes with no reduction in the tests carried over from the deleted symbols.

## 9. Verify end to end

- [x] 9.1 `swift build` is warning-free and the full suite passes on the host.
- [x] 9.2 Package a signed bundle with `Scripts/bundle.sh`, install it, and confirm the Accessibility grant still holds or re-grant it.
- [ ] 9.3 Exercise Command+, with the main window open, and again with it closed, confirming the window comes forward with Settings selected in both cases.
- [ ] 9.4 Exercise the Notes surface over a real archive: appear, search, change the time window, refresh, and confirm the window stays responsive and the list is correct.
- [ ] 9.5 Navigate a Notes row with VoiceOver and confirm every pointer-reachable action is operable.
- [ ] 9.6 Capture a real meeting end to end and confirm the status presentations, the transcript save, and the summary all behave as before.
- [x] 9.7 Update `STATUS.md`, then commit inside the git-ops container and archive the change.

## 10. Verification notes

- [x] 10.1 Added `Tests/StenoTests/SurfaceRenderingTests.swift`: renders every surface, every capture state, every summarization status, and the brand mark, so SwiftUI actually evaluates each `body`. Asserts drawn pixels rather than image size, because the size is imposed by the `.frame()` and is reported even for a blank render. Validated by injecting a NaN into the brand glyph's path: the size-only version passed, the drawn-pixel version failed as it should.
- [x] 10.2 Fixed a test-isolation defect found during that work: this suite and the Notes browser suite left `SummarizationCoordinator.logsDirectory` at its default, so running the tests appended entries to the real `~/.steno/logs/summarization.jsonl`. Both now point at a temp directory, every test-constructed coordinator was audited, and the ten injected lines were removed from the user's log.

Tasks 9.3 through 9.6 are the manual UI passes and stay unchecked: this terminal has neither screen-recording nor Apple Events permission, so the window could not be driven or captured from here. What was verified instead: the signed bundle installs, launches, and runs for minutes over a real 74-transcript archive with no crash report and no log error originating in Steno, and the render tests exercise the same view bodies off-screen. The four manual checks are Command+, with the window closed, the Notes surface over a real archive, VoiceOver row navigation, and a live meeting capture end to end.
