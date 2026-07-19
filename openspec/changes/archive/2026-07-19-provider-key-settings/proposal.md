## Why

Summarization works, but only for someone who knows to export an environment variable before launching the app from a terminal. There is no way to enter a provider key inside Steno, and a key set in a shell is not seen by the app when it is launched from Finder. The Settings surface is still a placeholder. This change makes Steno self-sufficient: enter the provider key in the app, store it securely in the Keychain, and control whether summaries run, all without touching a terminal or a JSON file.

## What Changes

- Build out the Settings surface (today a placeholder) with a provider-key field, an enable-summaries toggle, and an automatic-on-session-end toggle.
- Store an entered key in the macOS Keychain and point the settings key reference at it, so the key survives Finder launches and is never written to the plaintext settings file.
- Let the user remove a stored key, reverting to the default environment-variable reference.
- Show which key source is active (Keychain, environment variable, or none) without ever displaying the secret.
- Display the active provider family, endpoint, model, and reasoning effort as read-only values. Editing these stays deferred to onboarding-setup.
- Add write and delete to the Keychain secret store, which today can only read.

## Capabilities

### New Capabilities
- `summarization-settings`: an in-app Settings surface to configure summarization, enter and manage the provider key in the Keychain, and view the active provider configuration, so the app can be configured without a terminal or manual JSON edits.

## Impact

- Extends `KeyResolver.swift`: the `SecretStore` protocol and `KeychainSecretStore` gain write and delete (`SecItemAdd`, `SecItemUpdate`, `SecItemDelete`). The read path is unchanged, so `KeyResolver` and the summarization pipeline are unaffected.
- Replaces the `SettingsView` placeholder with a real Form, backed by a testable settings model so the key and toggle logic is unit tested without the real Keychain or any UI test.
- Writes the provider key to a Keychain generic-password item (service `dev.steno.Steno`, account `provider-key`) and, on save, sets the settings key reference to that item. The plaintext settings file still stores only a reference, never the secret.
- The `SummarizationCoordinator` already reloads settings from disk on every run, so changes made in Settings take effect on the next summarization with no new wiring.
- No change to capture or to the summarization pipeline itself. This is a configuration surface only.
- Full provider-configuration editing (endpoint, model, provider family, reasoning) remains deferred to onboarding-setup; this change displays those values read-only.
