## Context

`ReasoningEffort` is persisted in the summarization settings and read by the provider factory only for `.openAICompatible`.
The Anthropic Messages, Bedrock runtime, and kiro-cli providers take no effort input, so their requests are the same whatever the setting holds.
The Details section still listed the effort for all of them.

## Goals / Non-Goals

**Goals:**
- Show the reasoning effort only where it changes the request.

**Non-Goals:**
- Sending the effort to Anthropic or Bedrock (a thinking budget), or removing the setting.

## Decisions

- One exhaustive `switch` on `ProviderFamily` (`sendsReasoningEffort`), beside `usesProviderKey`, so a new family must state whether it sends the effort.
- The row reads the configured family, not the picker's `selectedProvider`: a hidden OpenAI-compatible setup reads as Bedrock in the picker but does send the effort.
- The test derives "carries the effort" from real requests: each family's provider is built by the default factory, run with two different efforts (Bedrock credentials and the kiro-cli subprocess faked), and its HTTP body, or kiro-cli arguments and stdin, compared.
  Bodies are compared as key-sorted JSON because `JSONEncoder` key order is not stable across encodes.

## Risks / Trade-offs

- If a later change maps the effort onto Anthropic or Bedrock, the predicate must flip with it; the test fails until it does.
