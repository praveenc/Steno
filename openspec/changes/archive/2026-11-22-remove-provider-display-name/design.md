## Context

Settings shows a `Picker("Provider", ...)` over `ProviderFamily.selectable`, labeled by `ProviderFamily.displayName`.
`SummarizationSettingsModel.providerDisplayName` is an older, host-derived name ("Amazon Bedrock", "OpenAI", "OpenRouter", or the bare host) from before the picker existed.
Only tests read it.

## Goals / Non-Goals

**Goals:**

- The spec describes the provider name Settings actually shows.
- No dead property and no tests that guard it.

**Non-Goals:**

- Changing any label on screen.
- Changing which families the picker offers, or how a non-selectable family reads in the picker (covered by "Provider selection").

## Decisions

- **Delete the property rather than show it.**
  Alternative: show it in a Details row of the AI Provider section.
  It lost because it would repeat the picker's label one row below with slightly different wording ("Amazon Bedrock" under "Amazon Bedrock (SigV4)"), and the only case where it says more, a hand-edited OpenAI-compatible endpoint, is a family the picker does not offer.
- **Keep the requirement, reworded, instead of removing it.**
  The user still needs to see which provider will be used; the requirement now names the mechanism that provides that.
- **Drop asserts, not whole tests, where a test checks more than the name.**
  `anthropicIsSelectedProvider` and the kiro-cli selection test check the selected family, key reference, and model; those checks stay.

## Risks / Trade-offs

- [A hand-edited OpenAI-compatible configuration no longer has any on-screen name for its host] → Accepted; the picker already reads such a family as Amazon Bedrock by the "Provider selection" requirement, and the property was never on screen.
