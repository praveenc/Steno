# Design

## Constraint
Claude on Bedrock Mantle answers only on the Anthropic Messages path
(`.../anthropic/v1/messages`), never on the OpenAI Responses path (`.../v1`).
The Mantle Messages API takes the same bearer token Steno resolves plus the
`anthropic-version: 2023-06-01` header, which AnthropicMessagesProvider already
sends.

## Migration approach
`SummarizationSettings.load(from:)` returns the on-disk values, not the defaults,
so changing only `defaults` would not repair an installed app. A pure
`normalized()` method runs after decode. It rewrites exactly one never-works
combination and nothing else:

- endpoint host contains `bedrock-mantle`, AND
- model name contains `anthropic` or `claude`, AND
- provider family is `openAICompatible`

When all three hold, the family becomes `anthropicMessages`, the auth scheme is
set to `bearer`, and the path is set to `/anthropic/v1`. OpenAI or gpt-oss models
on Mantle, and any non-Mantle endpoint, fail at least one condition and pass
through unchanged.

## Data safety
The migration is applied in memory at load; it does not write back to the
settings file unless the app saves settings for another reason. No transcript or
summary file is touched.
