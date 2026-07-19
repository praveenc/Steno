## MODIFIED Requirements

### Requirement: Provider families and endpoints
Steno SHALL support an OpenAI-compatible provider that reaches AWS Bedrock (via the Mantle endpoint), OpenAI, OpenRouter, and any custom OpenAI-compatible endpoint by configuration alone, and SHALL support an Anthropic Messages provider. Anthropic (Claude) models on Bedrock Mantle SHALL be reached through the Anthropic Messages API path (`.../anthropic/v1/messages`) with the `anthropic-version` header, not through the OpenAI Responses path. The provider family, endpoint base URL, and model SHALL be configuration, not code.

#### Scenario: Claude on Bedrock Mantle uses the Anthropic Messages path
- **WHEN** the default configuration runs with the Claude model on Bedrock Mantle
- **THEN** the request is sent to the Anthropic Messages path (`.../anthropic/v1/messages`) with the bearer token and the `anthropic-version` header

#### Scenario: OpenAI-compatible provider reaches Bedrock Mantle
- **WHEN** the OpenAI-compatible provider runs with a Mantle endpoint and an OpenAI-family model
- **THEN** it sends an OpenAI Responses request to the Bedrock Mantle endpoint with the configured model

#### Scenario: Switching endpoints without code changes
- **WHEN** the endpoint base URL, model, and key are changed to a different OpenAI-compatible provider
- **THEN** the same OpenAI-compatible provider reaches that provider without any code change

#### Scenario: Anthropic Messages provider
- **WHEN** the Anthropic Messages provider is selected with a valid configuration
- **THEN** it sends an Anthropic Messages request to the configured endpoint and returns a structured meeting summary

### Requirement: Summarization configuration and defaults
Steno SHALL persist summarization settings (enablement, provider family, endpoint base URL, model, reasoning effort, key reference, automatic-on-end, minimum transcript length, and the summaries directory) with safe defaults, so that summarization can run before a dedicated settings UI exists. The defaults SHALL be the Bedrock Mantle Anthropic Messages endpoint in us-west-2 (`https://bedrock-mantle.us-west-2.api.aws/anthropic/v1`) with the Anthropic Messages provider family and model `global.anthropic.claude-sonnet-4-6` at high reasoning effort.

#### Scenario: Defaults apply on first use
- **WHEN** no summarization settings file exists
- **THEN** Steno uses the built-in defaults (Bedrock Mantle Anthropic Messages endpoint, us-west-2, `.../anthropic/v1`, `global.anthropic.claude-sonnet-4-6`, high reasoning effort) and does not fail

#### Scenario: Disabled by configuration
- **WHEN** summarization is disabled in settings
- **THEN** the pipeline does not call any provider and writes no summary file

## ADDED Requirements

### Requirement: Self-healing settings migration for Claude routing
Loading summarization settings SHALL repair an older on-disk configuration that pairs an Anthropic (Claude) model with the OpenAI-compatible provider family on a Bedrock Mantle endpoint, because that combination never succeeds. The repair SHALL set the provider family to Anthropic Messages, set the bearer auth scheme, and set the endpoint path to `/anthropic/v1`, and SHALL leave any other configuration untouched. The repair SHALL NOT require a manual step and SHALL NOT modify unrelated fields.

#### Scenario: Older Claude-on-OpenAI-path file self-heals on load
- **WHEN** a settings file has the OpenAI-compatible family, a Mantle endpoint, and an Anthropic (Claude) model
- **THEN** loading it yields the Anthropic Messages family, the `/anthropic/v1` base, and the bearer auth scheme, with the model and other fields unchanged

#### Scenario: OpenAI model on Mantle is left unchanged
- **WHEN** a settings file has the OpenAI-compatible family, a Mantle endpoint, and an OpenAI-family model
- **THEN** loading it leaves the provider family, endpoint, and model unchanged

#### Scenario: Non-Mantle endpoint is left unchanged
- **WHEN** a settings file targets a non-Mantle endpoint
- **THEN** loading it leaves the provider family and endpoint unchanged
