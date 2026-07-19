## Why

Steno now captures clean, deduplicated transcript files, but a raw transcript is not a note. This change delivers the intelligence step: turn a captured transcript into a structured meeting summary (overview, participants, key points, decisions, action items, follow-ups) through a pluggable AI provider, and do it the moment a meeting ends so the summary is ready instantly. It is the payoff the app exists for and the input the later notes-vault stage formats into an Obsidian note.

## What Changes

- Introduce a pluggable summarization provider abstraction so the backend can be selected and swapped without changing the pipeline.
- Target the OpenAI Responses API as the primary wire contract, so a single HTTP client works across AWS Bedrock (via the Mantle endpoint), OpenAI, OpenRouter, and any OpenAI-compatible endpoint by changing only the base URL, model, and key.
- Ship an Anthropic Messages provider as well, so Anthropic models are reachable directly or through Bedrock Mantle.
- Default to AWS Bedrock Mantle in us-west-2 with model `global.anthropic.claude-sonnet-4-6` and high reasoning effort.
- Authenticate with a bearer token (the Bedrock API key, or a provider API key), read from the environment or the macOS Keychain and never persisted in plaintext settings.
- Define a structured meeting-summary content model and a deterministic Markdown renderer, so the on-disk format is owned by Steno, not the model.
- Add summarization settings (enablement, provider selection, endpoint, model, reasoning effort, auth reference, automatic-on-end, minimum transcript length, summaries directory) with sensible defaults.
- Run summarization as a best-effort pipeline (read transcript, call provider, render Markdown, write a summary file) that never blocks or breaks capture.
- Trigger summarization automatically the moment a capture session ends (when enabled and configured and the transcript meets a minimum length), with a single-flight guard and a launch-time backfill for transcripts missed while the app was closed, plus a manual "Summarize" action.
- Surface summarization status in the UI (idle, summarizing, done, failed) without spamming the user.

## Capabilities

### New Capabilities
- `transcript-summarization`: turn a captured transcript into a structured meeting summary through a pluggable provider (OpenAI-compatible providers including Bedrock Mantle, OpenAI, OpenRouter, and custom endpoints, plus Anthropic Messages), render it to Markdown, and write one summary file per transcript, best-effort and triggered on meeting end.

## Impact

- New summarization code in `StenoCore` (a `Summarize` area): a `SummarizationProvider` protocol, an `OpenAICompatibleProvider` and an `AnthropicMessagesProvider`, an `HTTPTransport` boundary for testability, a `MeetingSummary` model, a Markdown renderer, a settings model, and a coordinator that runs the pipeline. The transport boundary keeps the network behind a swappable seam so request building, response decoding, rendering, configuration, and orchestration stay unit testable without network or credentials.
- Adds outbound HTTPS to the configured provider endpoint (Bedrock Mantle by default). No AWS SDK dependency in this change: the default bearer-token path uses only URLSession and JSON. AWS SigV4 named-profile authentication is a planned fast-follow and is out of scope here.
- Sends transcript content to the configured provider over the network. This is the first time Steno transmits content off the machine; it is gated on being enabled and configured, and skips cleanly otherwise.
- Reads the provider key from the environment or the macOS Keychain; it is never written to the plaintext settings file. The onboarding-setup stage will collect the key and provider choice; this change defines the settings model and safe defaults so summarization can run before that UI exists.
- Writes one summary file per transcript to a summaries directory. The Obsidian vault layout, index, and linking belong to notes-vault, which will consume or supersede these summaries.
- No change to capture behavior. Summarization is decoupled from the capture engine and triggered at the app layer when a session ends.
- Precondition for real output: a valid key for the configured provider (for Bedrock Mantle, a Bedrock API key with model access in us-west-2).
