# Route Anthropic models through the Anthropic Messages API

> SUPERSEDED by bedrock-sigv4-auth (archived 2026-07-19).
> This proposal was archived for the historical record only; its spec delta
> was intentionally NOT applied. Field testing showed the Mantle bearer path
> for Claude returns 401/403, so it was replaced by AWS SigV4 request signing
> against bedrock-runtime. The live transcript-summarization spec reflects the
> SigV4 design, not the Anthropic Messages / Mantle routing described below.

## Why
Summarization never produced a file. The default configuration sent Claude
(`global.anthropic.claude-sonnet-4-6`) through the OpenAI Responses path on
Bedrock Mantle (`.../v1`), but Claude on Mantle only answers on the Anthropic
Messages path (`.../anthropic/v1/messages`). Every run failed, and because the
existing settings file on disk still holds that broken combination, fixing only
the built-in defaults would not repair an already-installed app.

The AWS Bedrock Anthropic Messages API is available on the Mantle endpoint with
the same Bedrock API key (bearer token) Steno already resolves, using the
`anthropic-version: 2023-06-01` header. Steno's AnthropicMessagesProvider
already matches that contract, so this is a configuration and migration fix, not
a provider rewrite.

## What Changes
- The built-in default provider family becomes Anthropic Messages and the
  default endpoint base becomes `https://bedrock-mantle.us-west-2.api.aws/anthropic/v1`,
  so a fresh install routes Claude on the correct path.
- Loading settings self-heals an older file that pairs an Anthropic (Claude)
  model with the OpenAI-compatible family on a Mantle endpoint: it is rewritten
  to the Anthropic Messages family and the `/anthropic/v1` base at load time,
  with no manual step and without touching any other configuration.
- OpenAI and gpt-oss models, and any non-Mantle endpoint, are left untouched.

## Impact
- Affected capabilities: transcript-summarization.
- Affected code: SummarizationSettings (defaults, a new normalized migration,
  load applies it). No provider, coordinator, or capture change.
- User effect: relaunching the app repairs the stale settings file
  automatically; the next Summarize run reaches Claude on the Messages API.
