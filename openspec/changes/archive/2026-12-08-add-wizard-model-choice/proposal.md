# Choose the model in the setup wizard

## Why

The setup wizard lets the user pick a provider and save a key, but not the model.
A new user then has to find Settings to pick a model, an AWS profile for Bedrock, or the free-models filter for OpenRouter.

## What Changes

- The wizard's summaries step shows the same model rows as Settings: the AWS profile and sign-in status for Bedrock, "Free models only" for OpenRouter, the model picker with its live list, and the Custom model field.
- Settings and the wizard share one view for these rows, so they cannot drift apart.
- Settings keeps every control it has today.

## Impact

- Specs: `onboarding-setup`.
- Code: `Sources/StenoCore/Surfaces/` (`ProviderSettingsViews.swift`, `SettingsView.swift`, `OnboardingView.swift`).
