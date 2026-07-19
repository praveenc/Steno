## 1. Proposal and spec

- [x] 1.1 Write proposal, design, and the onboarding-setup delta
- [x] 1.2 `openspec validate onboarding-setup --strict` reports valid

## 2. Persistence and model

- [x] 2.1 Add `OnboardingState` (Codable, lenient decode, `onboarding.json` under Application Support/Steno)
- [x] 2.2 Add `OnboardingModel` (@MainActor @Observable) tracking step and completion, with `isSetupNeeded`, `advance`, `back`, `finish`, `presentAgain`

## 3. Setup flow UI

- [x] 3.1 Add `OnboardingView` sheet with welcome, Accessibility, summaries, and done steps plus Next, Back, and Finish
- [x] 3.2 Accessibility step shows grant state, opens System Settings, reflects a grant made during setup, and allows continue
- [x] 3.3 Summaries step embeds the existing mode picker, provider picker, and Keychain key field bound to `SummarizationSettingsModel`

## 4. Shell wiring

- [x] 4.1 `AppModel` owns an `OnboardingModel`
- [x] 4.2 `RootView` presents the sheet on first run and dismisses on finish, returning to Notes
- [x] 4.3 `SettingsView` gains a Run setup again control that re-presents the flow and re-checks permission

## 5. Tests

- [x] 5.1 First launch with no marker needs setup; a completed marker does not
- [x] 5.2 Finishing marks setup complete and persists across reload
- [x] 5.3 Step navigation advances welcome to done and back
- [x] 5.4 `presentAgain` re-presents the flow without wiping settings
- [x] 5.5 Saving a key in the summaries step writes to the Keychain, not the settings file (fake secret store)

## 6. Validation

- [x] 6.1 `swift build` succeeds with no new package dependency
- [x] 6.2 `swift test` passes, including the new tests
- [x] 6.3 `openspec validate onboarding-setup --strict` reports valid
- [x] 6.4 Dash-lint the change and any new source (no em or en dashes)
- [x] 6.5 Rebuild the app bundle via `Scripts/bundle.sh`
