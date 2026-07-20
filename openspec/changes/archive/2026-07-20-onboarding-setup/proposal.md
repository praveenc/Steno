## Why

Steno has no first-run guidance. On a fresh install the user lands on an empty
Notes list with an app that is often untrusted for Accessibility (each ad-hoc
re-signed build drops the grant), and must discover on their own that they need
to grant Accessibility and, for Amazon Bedrock, provide a key. There is also no
in-app way to re-run this setup after a reinstall drops the grant: the only
recovery today is knowing to open Settings and re-check by hand.

A guided setup flow closes the last item on the roadmap and turns install and
reinstall into a short, guided path instead of tribal knowledge.

## What Changes

- Add a first-run setup flow presented over the main window the first time
  Steno launches, skipped on later launches once completed. Completion persists
  to a small settings file.
- Guide the Accessibility grant: show whether it is granted, open the macOS
  Accessibility settings pane, and reflect a grant made during setup without a
  relaunch. Let the user continue even if it is not yet granted, since watching
  self-heals when permission arrives.
- Set up summarization in one step: choose the mode (off, manual, automatic),
  choose the provider (Amazon Bedrock via SigV4 or the local kiro-cli login),
  and for Bedrock store a provider key in the Keychain or keep an
  already-resolved source. Reuses the existing settings models and Keychain
  storage; no secret value is shown.
- Finish marks setup complete and returns to Notes. Settings gains a Run setup
  again control that re-presents the flow and re-checks the Accessibility grant,
  so a reinstall that drops the grant is recoverable in-app.

## Capabilities

### Added Capabilities
- `onboarding-setup`: a guided first-run flow covering Accessibility, provider
  and key, and summarization mode, with persisted completion and in-app
  re-entry from Settings.

## Impact

- New `OnboardingState` (persisted `onboarding.json`, lenient decode) and a
  testable `OnboardingModel` tracking the current step and completion.
- New `OnboardingView` sheet with welcome, Accessibility, summaries, and done
  steps, reusing `SummarizationSettingsModel` (mode, provider, key) and the
  capture engine's permission state.
- `RootView` presents the sheet on first run based on the model; `AppModel`
  owns the onboarding model so it can be re-checked and re-run.
- `SettingsView` gains a Run setup again control.
- No change to the capture engine's transcript output, the summarization
  pipeline, or any existing on-disk artifact; only a new completion marker file
  is added.
