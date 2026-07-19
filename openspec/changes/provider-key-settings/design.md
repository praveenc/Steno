## Context

Summarization (transcript-summarization) shipped with safe defaults and reads its provider key from an environment variable or the Keychain, but with no in-app way to set that key. The `SummarizationSettings` model persists to `~/Library/Application Support/Steno/summarization-settings.json` and stores only a `keyReference` (an environment variable name or a Keychain service and account), never the secret. `KeychainSecretStore` can read a generic-password item but cannot write or delete one. The Settings surface is a labeled placeholder that app-shell always intended a feature change to replace.

## Goals

- Enter and store a provider key from inside the app, securely, surviving Finder launches.
- Turn summarization on or off and control automatic-on-end from the app.
- Make the active configuration and key source legible without revealing the secret.

## Non-Goals

- Editing the provider family, endpoint, model, or reasoning effort in the UI. That richer configuration belongs to onboarding-setup (deferred D.2). This change shows those values read-only.
- A first-run onboarding wizard. Deferred to onboarding-setup.
- AWS SigV4 named-profile authentication. Deferred fast-follow (D.1).
- Browsing past transcripts or summaries. That is the next change, notes-browser (a slim slice of notes-vault).

## Decisions

### Store the key in the Keychain, reference it from settings
When the user saves a key, Steno writes it to a Keychain generic-password item (service `dev.steno.Steno`, account `provider-key`) and sets `keyReference` to `.keychain(service:account:)`. The plaintext settings file keeps only the reference. This matches the existing contract (the token is never persisted in settings) and fixes the Finder-launch gap, since the Keychain is reachable regardless of how the app started. Removing the key deletes the item and reverts `keyReference` to the default `.environment("AWS_BEARER_TOKEN_BEDROCK")`.

### Add write and delete to SecretStore, keep the read path intact
`SecretStore` gains `set(_:service:account:)` and `remove(service:account:)`; `KeychainSecretStore` implements them with `SecItemAdd`, falling back to `SecItemUpdate` when the item already exists, and `SecItemDelete`. `KeyResolver` still only reads, so summarization is unchanged. Tests use an in-memory fake store, so no test touches the real Keychain.

### Put the logic in a testable model, not the View
A `@MainActor @Observable` settings model owns load, save, key-source detection, save-key, and remove-key. The SwiftUI `SettingsView` is a thin Form bound to it. This keeps the behavior unit testable with Swift Testing (inject a fake secret store and a temporary settings file), since the SwiftUI views themselves are not unit tested here.

### Key source is derived, never the secret
The model reports one of three states (Keychain, a named environment variable, or none) by inspecting `keyReference` and asking the resolver whether a value resolves. The secret itself is never read back into the UI; the entry field is write-only (a SecureField that saves, then clears).

## Open Questions

- Whether to validate the key with a live provider call on save. Deferred: validation belongs with the richer onboarding-setup flow. This change stores the key and lets the next summarization surface any authentication error through the existing status.
