# transcript-summarization Specification

## Purpose
TBD - created by archiving change summarize-transcripts. Update Purpose after archive.
## Requirements
### Requirement: Pluggable summarization provider
Steno SHALL define a summarization provider abstraction that takes a transcript and its meeting context and returns a structured meeting summary, so that the summarization backend can be selected and swapped without changing the rest of the pipeline.

#### Scenario: A configured provider produces a summary
- **WHEN** the pipeline runs with a selected provider and a transcript
- **THEN** the provider returns a structured meeting summary for that transcript

#### Scenario: The provider is swapped
- **WHEN** a different provider is selected in configuration
- **THEN** the pipeline uses the newly selected provider without any other code change

### Requirement: Provider families and endpoints
Steno SHALL support an OpenAI-compatible provider that reaches AWS Bedrock (via the Mantle endpoint), OpenAI, OpenRouter, and any custom OpenAI-compatible endpoint by configuration alone, and SHALL support an Anthropic Messages provider. The provider family, endpoint base URL, and model SHALL be configuration, not code.

#### Scenario: OpenAI-compatible provider targets Bedrock Mantle by default
- **WHEN** the OpenAI-compatible provider runs with the default configuration
- **THEN** it sends an OpenAI Responses request to the Bedrock Mantle endpoint with the configured model

#### Scenario: Switching endpoints without code changes
- **WHEN** the endpoint base URL, model, and key are changed to a different OpenAI-compatible provider
- **THEN** the same OpenAI-compatible provider reaches that provider without any code change

#### Scenario: Anthropic Messages provider
- **WHEN** the Anthropic Messages provider is selected with a valid configuration
- **THEN** it sends an Anthropic Messages request to the configured endpoint and returns a structured meeting summary

### Requirement: Provider authentication and key handling
Steno SHALL authenticate to a provider with a bearer token, read from the environment or the macOS Keychain, and SHALL NOT persist the token in the plaintext settings file. The settings SHALL store only a reference to the key location, not the secret.

#### Scenario: Bearer token supplied from the environment
- **WHEN** the configured key reference points to an environment variable that holds a bearer token
- **THEN** the provider sends the request with that token as a bearer credential and no token is written to settings

#### Scenario: No usable key present
- **WHEN** summarization is enabled but no bearer token can be resolved from the configured reference
- **THEN** the pipeline records a not-configured status and calls no provider

### Requirement: Meeting summary model and Markdown rendering
Steno SHALL represent a summary as a structured value (title, overview, participants, key points, decisions, action items with optional owners, and follow-ups, with optional topics) and SHALL render that value to Markdown deterministically, so that the on-disk format is owned by Steno rather than by the model.

#### Scenario: Structured summary renders to Markdown
- **WHEN** a structured meeting summary is rendered
- **THEN** the output is Markdown with a stable section layout derived only from the summary's fields

#### Scenario: Empty sections are omitted
- **WHEN** a summary has no items for an optional section
- **THEN** the rendered Markdown omits that section rather than emitting an empty heading

### Requirement: Summarization configuration and defaults
Steno SHALL persist summarization settings (enablement, provider family, endpoint base URL, model, reasoning effort, key reference, automatic-on-end, minimum transcript length, and the summaries directory) with safe defaults, so that summarization can run before a dedicated settings UI exists. The defaults SHALL be the Bedrock Mantle endpoint in us-west-2 with model `global.anthropic.claude-sonnet-4-6` at high reasoning effort.

#### Scenario: Defaults apply on first use
- **WHEN** no summarization settings file exists
- **THEN** Steno uses the built-in defaults (Bedrock Mantle, us-west-2, `global.anthropic.claude-sonnet-4-6`, high reasoning effort) and does not fail

#### Scenario: Disabled by configuration
- **WHEN** summarization is disabled in settings
- **THEN** the pipeline does not call any provider and writes no summary file

### Requirement: Best-effort summarization pipeline
Steno SHALL run summarization as a best-effort pipeline that reads a transcript, calls the provider, renders Markdown, and writes one summary file, and that SHALL NOT block, delay, or fail the capture of transcripts under any error.

#### Scenario: Successful summarization writes one file
- **WHEN** the pipeline runs successfully for a transcript
- **THEN** exactly one summary file is written for that transcript in the summaries directory

#### Scenario: Provider failure does not affect capture
- **WHEN** the provider fails (no key, no model access, a network error, or a decode failure)
- **THEN** no summary file is written, the failure is recorded as a status, and the transcript and capture are unaffected

#### Scenario: Summarization is skipped when unconfigured
- **WHEN** summarization is enabled but no usable provider configuration is present
- **THEN** the pipeline skips cleanly and records a not-configured status without error

### Requirement: Summarization triggers
Steno SHALL trigger summarization automatically the moment a capture session ends, if summarization is enabled and configured and the transcript meets a configured minimum length, and SHALL enforce a single-flight guard so at most one summarization runs at a time. Steno SHALL also backfill saved transcripts that lack a summary at launch, and SHALL offer a manual action to summarize a saved transcript on demand.

#### Scenario: Automatic summarization on session end
- **WHEN** a capture session ends and its transcript is saved, summarization is enabled and configured, and the transcript meets the minimum length
- **THEN** Steno summarizes that transcript without further user action

#### Scenario: Trivially short transcript skipped
- **WHEN** a saved transcript is shorter than the configured minimum length
- **THEN** Steno does not summarize it and records a skipped status

#### Scenario: Single-flight guard
- **WHEN** a summarization is already running and another session ends
- **THEN** Steno does not start a second concurrent summarization and processes the new transcript after the running one completes

#### Scenario: Launch-time backfill
- **WHEN** Steno launches and finds saved transcripts that have no corresponding summary file
- **THEN** Steno summarizes those transcripts subject to the same enablement, configuration, and minimum-length rules

#### Scenario: Manual summarization on demand
- **WHEN** the user invokes the manual summarize action for a saved transcript
- **THEN** Steno runs the summarization pipeline for that transcript regardless of the automatic setting

### Requirement: Summarization status in the UI
Steno SHALL show summarization status (idle, summarizing, done, or failed) for the most recent transcript without emitting a separate notification for every step.

#### Scenario: Status reflects a running summary
- **WHEN** summarization is running for the most recent transcript
- **THEN** the UI shows a summarizing status

#### Scenario: Status reflects the outcome
- **WHEN** summarization finishes or fails
- **THEN** the UI shows a done status with a way to reveal the summary file, or a failed status with a short reason

