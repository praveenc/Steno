## Why

Settings > AI Provider > Details showed a read-only `Reasoning: High` row for every provider.
Only the OpenAI-compatible provider sends the reasoning effort; Amazon Bedrock, Anthropic, and kiro-cli ignore it.
So for every provider the picker offers, the row described a setting with no effect.

## What Changes

- The Reasoning row is shown only when the configured provider family sends the reasoning effort.
- `ProviderFamily.sendsReasoningEffort` is the single predicate: true for OpenAI-compatible, false for the others.
- Not in this change: removing the reasoning effort setting, mapping it onto Anthropic or Bedrock requests, or changing the OpenAI-compatible provider.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `summarization-settings`: Read-only provider configuration display (reasoning effort shown only for a provider that sends it).

## Impact

- `Sources/StenoCore/Summarize/SummarizationTypes.swift`: `ProviderFamily.sendsReasoningEffort`.
- `Sources/StenoCore/Surfaces/SettingsView.swift`: the Reasoning row is gated on the predicate.
- New `Tests/StenoTests/ReasoningRowTests.swift`.
