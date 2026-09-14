## Context

`ProviderFamily` already has four cases and `SummarizationCoordinator.defaultProviderFactory` already constructs a provider for each, including `AnthropicMessagesProvider` with its `x-api-key` scheme.
`KeyReference.keychain` and `KeyResolver` already resolve a bearer key, `KeychainSecretStore` stores it, and `SettingsView` and `OnboardingView` already have a working Save Key and Remove Key path that writes to the Keychain and points the reference at it.
The only thing standing between a user and Anthropic summarization is `SummarizationSettingsModel`: `selectProvider(_:)` maps every non-kiro family to Bedrock, `selectedProvider` returns only `.kiroCLI` or `.bedrockRuntimeSigV4`, and both pickers hardcode those two entries.

The two-option picker was a deliberate scoping decision, not a constraint.
The archived `2026-07-19-kiro-cli-provider/design.md` says: "This is the smallest control that delivers the ask; the full multi-provider editor (OpenAI, Anthropic, custom endpoints) stays deferred to onboarding-setup."
That deferral was never picked up.
Nothing in the archive records an internal or technical reason to keep other families hidden, so the parked question from the session seed is answered: the collapse is safe to undo one family at a time.

Latent fault found while reading: `removeKey()` always reverts to `SummarizationSettings.defaults.keyReference`, which is `.awsProfile("001")`.
Under an Anthropic configuration that would point the Anthropic provider at an AWS profile, and `KeyResolver` would hand the profile name to the provider as the API key.
This change fixes it because it becomes reachable, not because it is Anthropic-specific.

Constraints: no secret in the settings file or any log; the Keychain item is a single fixed `ProviderKeyStore` location; models are `@MainActor @Observable`; Swift 6.1 strict concurrency; the settings file format must keep loading older files leniently.

## Goals / Non-Goals

**Goals:**

- Anthropic (API key) is a selectable provider in both pickers, with a one-shot configuration that leaves nothing inherited from the previous provider.
- The stored Keychain key, when present, is used the moment Anthropic is selected; otherwise the reference points at `ANTHROPIC_API_KEY` so a shell-provided key works with no UI step.
- Removing a key reverts to the active provider's own default reference.
- A curated Claude model list, default first, with Custom still available.
- Every new rule has a test that was shown to fail before the rule existed.
- One end-to-end coordinator test drives the real `defaultProviderFactory` for the Anthropic family against a fake transport, since that factory is currently untested.

**Non-Goals:**

- OpenAI, OpenRouter, and generic OpenAI-compatible selection (each is its own later change).
- Reasoning-effort mapping to the Anthropic thinking budget (an existing documented follow-up in `SummarizationTypes.swift`).
- Live model listing from the Anthropic Models API (a curated list matches how Bedrock is handled; revisit if the list goes stale faster than releases).
- Editing the endpoint URL (the read-only display requirement stands).
- Any change to the provider implementations or to `normalized()`.

## Decisions

### Selection sets the whole configuration; no field is inherited

`selectProvider(.anthropicMessages)` writes family, endpoint, `authScheme`, model, reasoning effort, and key reference in one step, exactly as the Bedrock and kiro-cli branches do.
Alternative: only flip the family and let the user fix the rest.
Rejected: a half-configured provider is the class of bug `normalized()` exists to repair, and leaving `authScheme` at `.bearer` would silently send an `Authorization` header the Anthropic API rejects.

### Anthropic defaults live on `AnthropicMessagesProvider`

`static let defaultBaseURL`, `defaultModel`, and `environmentKeyName` on the provider, mirroring `KiroCLIProvider.defaultModel` and `previousDefaultModel`.
Alternative: put them on `SummarizationSettings` beside the Bedrock defaults.
Rejected: the Bedrock values sit there because Bedrock is the app-wide default; per-provider constants belong on the provider so the next three changes follow one pattern.

Values, checked against the Anthropic models overview on 2026-09-13: endpoint `https://api.anthropic.com/v1` (the provider appends `messages`, and the existing test already uses this base), default model `claude-sonnet-5` (the current Sonnet, fast and the best cost balance for meeting notes; Opus and Fable are listed above it in the catalog for users who want them).
Environment variable `ANTHROPIC_API_KEY`, the name Anthropic's own SDKs read.

### Key reference on selection: Keychain if stored, else environment

On `selectProvider(.anthropicMessages)` the model asks the secret store whether the fixed `ProviderKeyStore` item holds a value.
If so the reference is `.keychain(...)`; otherwise `.environment("ANTHROPIC_API_KEY")`.
Alternative: always `.environment` and require Save Key.
Rejected: the user's stored key would show as ignored until they re-saved it, which reads as a bug.
Alternative: always `.keychain`.
Rejected: `keySource` would show "No key configured" for a user whose key is in their shell, and `KeyResolver` would return nil for a working setup.

The Keychain item is shared across bearer-key providers by design (one `ProviderKeyStore` location).
Switching from Anthropic to a later OpenAI provider will therefore reuse the same stored key.
That is acceptable now (only one bearer provider is selectable) and is noted as a decision for the OpenAI change to make: per-provider Keychain accounts or an explicit re-save.

### `removeKey()` reverts to the active family's default reference

A private `defaultKeyReference(for family:)` returns `.awsProfile(settings.awsProfileName)` for Bedrock, `.environment(ANTHROPIC_API_KEY)` for Anthropic, `.kiroCLI` for kiro-cli, and the app default for anything else.
`removeKey()` uses it instead of the global default.
This also corrects Bedrock: today Remove Key resets a customized profile to `"001"`, which the AWS-profile requirement says must be remembered.
The existing `removeKeyRevertsToDefault` test passes either way because the default profile is `"001"`; a new test sets a different profile first so the fix is observable.

### `selectedProvider` recognizes Anthropic; OpenAI-compatible still reads as Bedrock

A `switch` returning the family for the three selectable cases and `.bedrockRuntimeSigV4` for `.openAICompatible`.
The doc comment is rewritten to say what the fallback is for.
Alternative: return the raw family and let the picker show nothing selected for an unlisted family.
Rejected: a `Picker` with a selection that matches no tag is a SwiftUI runtime warning and an empty control.

### Model catalog: a curated Anthropic list, same shape as Bedrock

`ModelCatalog.anthropicModels` with the default first, and `options(for:)` becomes a `switch`.
The list, from the models overview: `claude-sonnet-5`, `claude-opus-5`, `claude-fable-5-1`, `claude-haiku-4-5-20251001`.
Alternative: query `GET /v1/models` live.
Rejected for now: it needs the key before the list can load, adds a network call to Settings, and the curated approach is what Bedrock uses; the Custom entry covers anything missing.

### Picker entries come from one list on the type

Designed as two inline `Text(...).tag(...)` lines, with extraction deferred to the OpenAI change.
Reversed during implementation: the render test for the provider form passed with the Anthropic entry deleted from the picker, because a `Picker` draws regardless of which tags it holds.
A test can only catch a missing entry if the entries are a value it can inspect, so `ProviderFamily.selectable` (display order) and `ProviderFamily.displayName` moved onto the type, both pickers iterate the list with `ForEach`, and `selectedProvider` falls back to the list's first entry.
The model suite asserts the list's exact contents.
The Anthropic family label changed from "Anthropic Messages" to "Anthropic (API key)" so all three entries follow one shape: provider, then how it authenticates.

### Hint and key-section gating by capability, not by family

`providerHint` gains an Anthropic branch.
The key section already gates on `selectedProvider == .kiroCLI`, so Anthropic falls into the key-entry branch with no change; the same holds in `OnboardingView.keySection`.
The AWS profile field already gates on `== .bedrockRuntimeSigV4`, so it disappears under Anthropic with no change.
No new view code beyond the picker `ForEach` and the hint.

### Every `selectProvider` branch resets `authScheme`

Found by the round-trip test, not by reading: only the Anthropic branch set `authScheme`, so Bedrock to Anthropic to Bedrock left `.anthropicApiKey` in a Bedrock configuration.
SigV4 ignores the field, so nothing broke today, but the OpenAI change would have inherited it into a bearer provider.
All three branches now set it, which is what "no field is inherited" requires.

### Testing

- `SummarizationSettingsModelTests`: select Anthropic (all fields, persistence); Anthropic reads back as selected; Keychain-present and Keychain-absent reference on selection; Remove Key under Anthropic reverts to the environment variable; Remove Key under Bedrock with a non-default profile keeps the profile; AWS profile survives Anthropic round trip; OpenAI-compatible still reads as Bedrock.
- `ModelCatalogTests`: Anthropic list has the default first and no Bedrock ids.
- `SummarizationCoordinatorTests`: a test that uses the real `defaultProviderFactory` with an Anthropic settings value, a `FakeSecrets` holding a key, and a `FakeTransport` returning an Anthropic envelope; asserts the request went to `/v1/messages` with `x-api-key` set and no `Authorization` header, and that a note was written.
  This is the only place the whole chain (settings, key resolution, factory, provider, transport) is exercised together.
- `SurfaceRenderingTests`: render `SettingsView` on the provider category under each of the three selectable providers, so the Anthropic branch of the form is drawn at least once.
- Every new test is fault-injected: break the rule, watch it fail, restore.

## Risks / Trade-offs

- [The stored Keychain key belongs to whichever bearer provider was last saved] → Only Anthropic is selectable now, so no cross-provider confusion is reachable; the OpenAI change must decide on per-provider accounts before it adds a second bearer provider.
- [Curated model list goes stale] → Custom entry accepts any id; the list is one array to update; a default-bump migration like `previousBedrockDefaultModel` can be added when the default changes.
- [Anthropic's `max_tokens` default of 8192 may truncate a long note] → Unchanged from the shipped provider; the rich-note prompt already scales depth to substance. Revisit only if the live test truncates.
- [Reasoning shown under Active Provider means nothing for Anthropic] → It already means nothing for kiro-cli and is displayed there too; the documented thinking-budget follow-up covers it.
- [A user on an older settings file with `providerFamily: anthropicMessages` set by hand suddenly sees Anthropic selected instead of Bedrock] → That is the correct reading of their file; `normalized()` only rewrites Bedrock-host configurations, so a real Anthropic endpoint is untouched.

## Migration Plan

No settings-file migration.
Older files load leniently as before.
A file already holding the Anthropic family now reads as Anthropic in the picker; nothing is rewritten on disk until the user changes something.
Rollback is a revert of the branch; no on-disk state is created that an older build cannot read.

## Open Questions

- End-to-end live check needs the user's real Anthropic key entered through Save Key at the machine, after install. The unit and coordinator tests cover everything up to the network boundary.
