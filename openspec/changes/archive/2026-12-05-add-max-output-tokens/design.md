## Context

- `Sources/StenoCore/Summarize/AnthropicMessagesProvider.swift` and `BedrockRuntimeProvider.swift` defaulted `maxTokens` to 8192, and the factory never passed a value.
- `BedrockRuntimeProvider` calls InvokeModel (`/model/<id>/invoke`), which for Anthropic models returns the Messages shape, `stop_reason` included; Converse (`stopReason`) is not used.
- `OpenAICompatibleProvider` sends `model`, `input`, and `reasoning` only, with no output limit; kiro-cli takes no limit.
- `CaptureSettings.clampGrace` is the existing clamp-to-step pattern.

## Goals / Non-Goals

**Goals:**

- The output limit is a user setting, sent by every family that has one.
- A note that stopped at the limit is visibly marked in the status, the log, and the Notes banner.

**Non-Goals:**

- Adding an output limit to the OpenAI-compatible body.
- Retrying or continuing a cut-off note.

## Decisions

### A cut-off note is `.done` with a token count

`Status.done(URL, cutOffAt: Int? = nil)` keeps one success case, so the refresh on `.done` in `RootView` and the status view keep working, and the banner matches `.done(_, cutOffAt: .some)`.
Alternative: a separate `.truncated(URL, Int)` status.
Rejected: every `.done` match would need a second arm, and a missed one would skip the Notes refresh.

### The provider reports the limit it hit on `MeetingSummary`

`MeetingSummary.cutOffAtTokens` is set by the provider from `StopReason.cutOffTokens(in:maxTokens:)`, which both HTTP providers share.
It is not decoded from model JSON, so a model cannot set it.
Alternative: change the provider protocol to return a tuple.
Rejected: every provider and test stub would change for a field only two providers fill.

### The row's visibility is pinned to the request

`ProviderFamily.sendsMaxOutputTokens` gates the row, and a property test builds each family's real request at two limits and checks the body differs exactly when the flag is true, as the Reasoning row test does.

## Risks / Trade-offs

- [A model's real ceiling is below the chosen limit] → The provider returns an HTTP error with its body, which the failed banner already shows.
