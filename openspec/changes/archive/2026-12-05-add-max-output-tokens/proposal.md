## Why

Long notes could be cut off with no sign of it.
`AnthropicMessagesProvider` and `BedrockRuntimeProvider` sent a fixed `max_tokens` of 8192 and never read the response's `stop_reason`, so a note that hit the limit was written and reported as complete.

## What Changes

- A persisted `maxOutputTokens` setting in `SummarizationSettings`, default 10240, clamped to 1024 to 65536 in steps of 1024; a settings file without the key yields the default, and a value changed on load is written back.
- `SummarizationCoordinator.defaultProviderFactory` passes the setting to the Anthropic Messages and Bedrock SigV4 providers; no fixed limit is left.
- Settings > AI Provider > Details shows a "Maximum note length" stepper, only for families that send the limit (`ProviderFamily.sendsMaxOutputTokens`: Anthropic Messages and Bedrock SigV4); stepping it saves and shows "Saved".
- Both providers read `stop_reason` from the response; on `max_tokens` the note is still written, the status is `.done` with the limit it stopped at, the log line carries the detail "Note was cut off at N tokens; raise Maximum note length in Settings", and the Notes list shows that message once in a dismissible banner.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `summarization-settings`: adds the Maximum note length setting.
- `transcript-summarization`: adds cut-off note detection.
