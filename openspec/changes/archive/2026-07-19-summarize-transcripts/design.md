## Context

Capture is done: Steno writes one deduplicated plain-text transcript per meeting to a capture directory. A transcript is raw dialogue, not a note. This change adds the intelligence step: read a transcript and produce a structured meeting summary through an AI provider, the moment a meeting ends.

Two facts shape the design. First, the default backend is AWS Bedrock, and Bedrock now exposes a Mantle endpoint (`https://bedrock-mantle.us-west-2.api.aws/v1`) that speaks the OpenAI Responses API, OpenAI Chat Completions, and the Anthropic Messages API. That means a single OpenAI-compatible HTTP client reaches Bedrock, OpenAI, OpenRouter, and any OpenAI-compatible endpoint by changing only the base URL, model, and key. Second, Steno is a slim, single-process macOS app that deliberately cut Node, Tauri, Python, and MCP. Any dependency this change adds must respect that: pure Swift, minimal footprint, and behind a protocol so the core stays testable without network or credentials.

The bearer-token path (a Bedrock API key or a provider key) needs zero AWS SDK dependency: just URLSession and JSON. That keeps v1 slim and defers AWS SigV4 named-profile signing (the only place an AWS SDK would be needed) to a fast-follow.

## Goals / Non-Goals

**Goals:**
- Turn a captured transcript into a structured meeting summary (title, overview, participants, key points, decisions, action items, follow-ups, optional topics).
- Keep the AI backend behind a `SummarizationProvider` protocol so the model call is swappable and the rest stays unit testable.
- Ship one OpenAI-compatible provider (default AWS Bedrock Mantle, plus OpenAI, OpenRouter, and custom endpoints) and one Anthropic Messages provider.
- Default to Bedrock Mantle in us-west-2 with model `global.anthropic.claude-sonnet-4-6` and high reasoning effort.
- Own the on-disk format: the provider returns structured data, and Steno renders Markdown deterministically.
- Authenticate with a bearer token read from the environment or the macOS Keychain, never persisted in plaintext settings.
- Run best-effort: summarization never blocks or breaks capture, and skips cleanly when disabled or unconfigured.
- Trigger automatically the moment a capture session ends (when enabled and configured), with a single-flight guard and a launch-time backfill, plus a manual invoke.

**Non-Goals:**
- AWS SigV4 named-profile authentication (the mode that would add the AWS SDK for Swift). It is a planned fast-follow; v1 uses bearer tokens only.
- A rich provider-configuration UI. That is onboarding-setup; this change ships a settings model with safe defaults so summarization can run before that UI exists.
- Writing Obsidian vault notes, an index, or backlinks. That is notes-vault, which consumes or supersedes these summary files.
- Heavy transcript preprocessing beyond the deduplication already done at capture. A light normalization pass may fold in later under process-transcripts.
- Streaming token-by-token display. The summary is produced and written as a unit.

## Decisions

**One OpenAI-compatible wire contract, Bedrock Mantle by default.**
The primary provider speaks the OpenAI Responses API over HTTP (URLSession plus JSON). Because Bedrock Mantle, OpenAI, OpenRouter, and custom OpenAI-compatible endpoints all accept the same request shape, one `OpenAICompatibleProvider` covers all of them: the base URL, model id, and key are configuration, not code. Default is Bedrock Mantle at `https://bedrock-mantle.us-west-2.api.aws/v1` with `global.anthropic.claude-sonnet-4-6`. Rationale: maximum reach for one implementation, and migrating providers is "swap base URL plus key."

**A second Anthropic Messages provider.**
`AnthropicMessagesProvider` speaks the Anthropic Messages API, reachable directly at `api.anthropic.com/v1` or through Bedrock Mantle's Messages family. Rationale: users who prefer Anthropic's native contract (or Anthropic-specific fields) are covered without bending the OpenAI-compatible path. Both providers satisfy the same `SummarizationProvider` protocol.

**Bearer-token auth, zero AWS SDK.**
Authentication is a bearer token: a Bedrock API key (env `AWS_BEARER_TOKEN_BEDROCK`) or a provider API key. Keys are read from the environment or the macOS Keychain and are never written to the plaintext settings file. Rationale: bearer tokens keep the default path dependency-free and work identically across all providers. SigV4 named-profile signing, which is where the AWS SDK for Swift would come in, is deferred to a fast-follow and kept behind the same protocol so it slots in without disturbing v1.

**`HTTPTransport` boundary for testability.**
A narrow `HTTPTransport` protocol (send a `URLRequest`, get back `(Data, HTTPURLResponse)`) sits under both providers. The real implementation is URLSession; a fake returns canned JSON. Rationale: the network and credential path is untestable in CI, but request building, response decoding, rendering, configuration, and orchestration are pure and must be unit tested without network or keys.

**Structured provider contract, Steno-owned rendering.**
`SummarizationProvider` exposes an async `summarize(_ request) async throws -> MeetingSummary`, where the request carries the transcript text and meeting context (title, platform, date, duration). The provider asks the model for strict JSON matching `MeetingSummary` and decodes it; a decode failure is a provider error handled best-effort. Steno then renders the value to Markdown deterministically. Rationale: the on-disk format is stable and testable regardless of model wording, downstream notes-vault parses a known shape, and rendering is pure logic covered by unit tests.

**Decouple summarization from the capture engine; trigger at the app layer on session end.**
The capture engine does not know about summarization. Steno is single-process and the engine already emits a first-class session-end signal (it finalizes the transcript and publishes a last-saved URL), so the app layer observes that signal and hands the transcript URL to a `SummarizationCoordinator` immediately. Rationale: dependencies point inward; capture must not gain a network or provider dependency, and because capture and summarization live in the same process, no file-watcher is needed (a watcher is only necessary when capture and processing are separate processes, as in the prior tool).

**Trigger safeguards borrowed from the prior tool.**
Three safeguards ride on the automatic trigger: a minimum-content threshold that skips trivially short transcripts (mirroring the prior tool's minimum-captions gate), a single-flight guard so at most one summarization runs at a time, and a launch-time backfill that summarizes saved transcripts still lacking a summary (the crash-recovery equivalent of a sweep). A manual "Summarize" action runs the pipeline for any transcript regardless of the automatic setting.

**Best-effort pipeline.**
Reading, calling the provider, rendering, and writing are wrapped so any failure (no key, no model access, network error, decode failure) is caught, recorded as a status, and never propagated into capture. Rationale: capture is the guarantee; summarization is an enhancement, mirroring the proven best-effort posture of the prior tool's later passes.

**One summary file per transcript, in a summaries directory.**
Each summary is written to `~/Library/Application Support/Steno/summaries/` with the transcript's stem and a `.summary.md` extension. Rationale: a simple, findable intermediate artifact that makes this change independently verifiable. notes-vault later reads these (or re-summarizes) and produces the Obsidian note with front matter, index, and links. This is an intermediate artifact, not the final note.

**Configuration via a settings model with defaults now; rich UI later.**
Summarization settings (enabled, provider family, endpoint base URL, model, reasoning effort, key reference, auto-on-end, minimum transcript length, summaries directory) live in a settings model persisted to JSON, with safe defaults; the key itself is a reference (env var name or Keychain item), never the secret. The editing UI is deferred to onboarding-setup, which collects the key and provider choice at install time. Rationale: this change should not block on building the settings UI; it needs only enough config to run.

## Risks / Trade-offs

- Sending transcript content to a provider is the first time Steno transmits content off the machine. Gate it on the enabled flag plus a usable configuration; skip cleanly otherwise; document it clearly.
- Provider access (a valid key, model access in the region) varies and can fail at runtime. Handle best-effort: report a clear status, never crash, never touch the transcript.
- Model output may not match the requested JSON shape. Ask for strict JSON, decode defensively, and treat a decode failure as a provider error surfaced in status.
- Bearer-only auth means users on SigV4-only setups cannot use their named AWS profiles in v1. Mitigation: the fast-follow adds SigV4 behind the same protocol; v1 documents that a Bedrock API key is required for the Bedrock path.
- Cost: each summary is a model call. Auto-on-end can be disabled, and the minimum-content threshold avoids paying for trivially short transcripts.

## Migration Plan

No prior data to migrate. Capture is unchanged. The build gains summarization code and no new package dependency (the bearer path uses only URLSession and JSON). `swift build` and `swift test` continue to work; summarization only runs when enabled and configured with a valid key. The deferred SigV4 fast-follow is the only step that would introduce the AWS SDK for Swift, and it slots in behind the existing protocol.

## Open Questions

- Keychain now or later: ship Keychain read in this change, or start with environment-variable-only key resolution and add Keychain when onboarding-setup lands? The settings model references a key location either way.
- Anthropic Messages provider in this change or as a fast-follow: the OpenAI-compatible provider alone reaches every default target (Bedrock Mantle included). Shipping the Anthropic provider now proves the two-adapter shape; deferring it keeps v1 smaller.
- Exact reasoning-effort parameter mapping across the OpenAI Responses shape and the Anthropic Messages shape (field name and allowed values differ), to be pinned when the providers are implemented.
