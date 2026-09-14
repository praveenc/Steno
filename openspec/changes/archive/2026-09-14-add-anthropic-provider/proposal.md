## Why

Steno already ships an Anthropic Messages provider, a Keychain-backed key store, and a settings model that can hold an Anthropic endpoint, but none of it is reachable: the provider picker offers only Amazon Bedrock and Kiro CLI, and the settings model collapses every other family to Bedrock.
A user with an Anthropic API key and no AWS account or kiro-cli login cannot summarize a meeting at all.
This is the first of four provider changes (Anthropic, then OpenAI, OpenRouter, and generic OpenAI-compatible), each shipped on its own.

## What Changes

- The provider picker in Settings and in guided setup gains a third entry, Anthropic (API key), alongside Amazon Bedrock (SigV4) and Kiro CLI (local login).
- Selecting Anthropic sets the whole configuration at once: the Anthropic Messages family, the `https://api.anthropic.com/v1` endpoint, the `x-api-key` authentication scheme, a default Claude model, and a key reference that points at the stored Keychain key when one exists and otherwise at the `ANTHROPIC_API_KEY` environment variable.
- The settings model reports Anthropic as the selected provider when it is configured, instead of reading it as Bedrock.
- Removing a stored key reverts to the active provider's default key reference (the `ANTHROPIC_API_KEY` variable for Anthropic, the remembered AWS profile for Bedrock) rather than always reverting to the Bedrock profile.
  This corrects a latent fault that would have pointed an Anthropic configuration at an AWS profile.
- The model catalog offers a curated list of current Claude models for the Anthropic provider, with the Custom entry still available for anything not listed.
- The Amazon Bedrock and Kiro CLI paths keep their current behavior; the remembered AWS profile still survives a round trip through any other provider.
- The OpenAI-compatible family stays unselectable in this change and continues to read as Bedrock in the picker, to be undone by the next change in the series.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `summarization-settings`: the Provider selection requirement gains Anthropic as a selectable provider with its own defaults and key behavior; the Removing a stored key requirement reverts to the active provider's default reference instead of a fixed environment variable.
- `onboarding-setup`: the Summarization setup step offers Anthropic as a provider and applies key entry to it.

## Impact

- `Sources/StenoCore/Summarize/SummarizationSettingsModel.swift`: `selectProvider(_:)`, `selectedProvider`, `removeKey()`, and a per-family default key reference.
- `Sources/StenoCore/Summarize/AnthropicMessagesProvider.swift`: static defaults for the Anthropic direct API (endpoint, model, environment variable), mirroring `KiroCLIProvider.defaultModel`.
- `Sources/StenoCore/Summarize/ModelCatalog.swift`: an Anthropic model list and a branch in `options(for:)`.
- `Sources/StenoCore/Surfaces/SettingsView.swift`, `OnboardingView.swift`, `ProviderSettingsViews.swift`: the third picker entry and its hint text; the shared binding's comment.
- Tests: `SummarizationSettingsModelTests`, `ModelCatalogTests`, a coordinator test that drives the Anthropic path end to end through the default provider factory against a fake transport, and a render test of the provider form under each selectable provider.
- No new dependencies, no new files beyond specs, no change to the provider implementations or to the settings file format.
- The Reasoning value shown under Active Provider remains informational only for Anthropic: the provider's thinking-budget mapping is an existing documented follow-up and is not part of this change.
