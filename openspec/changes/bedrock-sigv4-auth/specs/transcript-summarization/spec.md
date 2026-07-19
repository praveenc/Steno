## MODIFIED Requirements

### Requirement: Provider families and endpoints
Steno SHALL support an OpenAI-compatible provider (for OpenAI, OpenRouter, and any custom OpenAI-compatible endpoint), an Anthropic Messages provider, and an Amazon Bedrock runtime provider that signs requests with AWS SigV4. The Bedrock runtime SigV4 provider SHALL be the path for Claude models on AWS Bedrock, because a bearer token does not authenticate for Claude on Bedrock from this app. The provider family, endpoint base URL, and model SHALL be configuration, not code.

#### Scenario: Bedrock runtime SigV4 provider is the default for Claude on Bedrock
- **WHEN** the default configuration runs with the Claude model on AWS Bedrock
- **THEN** it sends a SigV4-signed InvokeModel request to `bedrock-runtime.<region>.amazonaws.com/model/<model>/invoke` with the native Anthropic body and returns a structured meeting summary

#### Scenario: OpenAI-compatible provider reaches an OpenAI-compatible endpoint
- **WHEN** the OpenAI-compatible provider runs with an OpenAI-compatible endpoint and model
- **THEN** it sends an OpenAI Responses request to that endpoint with the configured model

#### Scenario: Switching endpoints without code changes
- **WHEN** the endpoint base URL, model, and key are changed to a different OpenAI-compatible provider
- **THEN** the same OpenAI-compatible provider reaches that provider without any code change

#### Scenario: Anthropic Messages provider
- **WHEN** the Anthropic Messages provider is selected with a valid configuration
- **THEN** it sends an Anthropic Messages request to the configured endpoint and returns a structured meeting summary

### Requirement: Provider authentication and key handling
Steno SHALL authenticate to a provider either with a bearer token (read from the environment or the macOS Keychain) for the OpenAI-compatible and Anthropic Messages providers, or with AWS SigV4 request signing for the Bedrock runtime provider, using AWS credentials resolved at call time from the environment or a named AWS profile. Steno SHALL NOT persist any secret or long-lived credential in the plaintext settings file: the settings SHALL store only a reference (an environment variable name, a Keychain location, or an AWS profile name), never the secret.

#### Scenario: Bearer token supplied from the environment
- **WHEN** the configured key reference points to an environment variable that holds a bearer token
- **THEN** the provider sends the request with that token as a bearer credential and no token is written to settings

#### Scenario: Bedrock runtime authenticates with SigV4 from an AWS profile
- **WHEN** the key reference is an AWS profile and credentials resolve for it
- **THEN** the Bedrock runtime request is signed with SigV4 and no secret is written to settings

#### Scenario: No usable credentials present
- **WHEN** summarization is enabled but no AWS credentials can be resolved for the configured profile
- **THEN** the pipeline records a failure status that names the missing credentials and writes no summary file

### Requirement: Summarization configuration and defaults
Steno SHALL persist summarization settings (enablement, provider family, endpoint base URL, model, reasoning effort, key reference, automatic-on-end, minimum transcript length, and the summaries directory) with safe defaults, so that summarization can run before a dedicated settings UI exists. The defaults SHALL be the Amazon Bedrock runtime endpoint in us-west-2 (`https://bedrock-runtime.us-west-2.amazonaws.com`) with the Bedrock runtime SigV4 provider family, model `global.anthropic.claude-sonnet-4-6` at high reasoning effort, and an AWS profile key reference.

#### Scenario: Defaults apply on first use
- **WHEN** no summarization settings file exists
- **THEN** Steno uses the built-in defaults (Bedrock runtime SigV4 provider, us-west-2, `https://bedrock-runtime.us-west-2.amazonaws.com`, `global.anthropic.claude-sonnet-4-6`, high reasoning effort, AWS profile reference) and does not fail

#### Scenario: Disabled by configuration
- **WHEN** summarization is disabled in settings
- **THEN** the pipeline does not call any provider and writes no summary file

## ADDED Requirements

### Requirement: SigV4 request signing for Bedrock
Steno SHALL sign Amazon Bedrock runtime requests with AWS Signature Version 4 for the `bedrock` service, computing the signature over the canonical request, the string to sign, and the derived signing key, and SHALL attach the `Authorization`, `X-Amz-Date`, and payload hash headers, adding a session token header when temporary credentials are used. AWS credentials SHALL be resolved at call time from environment variables, a static profile, or a profile `credential_process`, and SHALL NOT be persisted.

#### Scenario: A Bedrock request carries a valid SigV4 authorization
- **WHEN** a Bedrock runtime request is prepared for signing
- **THEN** it carries an `Authorization` header beginning `AWS4-HMAC-SHA256` with the signed headers and signature, an `X-Amz-Date` header, and the payload SHA256 hash header

#### Scenario: Temporary credentials add a session token header
- **WHEN** the resolved AWS credentials include a session token
- **THEN** the signed request includes and signs the `x-amz-security-token` header

#### Scenario: Credentials are resolved fresh per call
- **WHEN** a Bedrock runtime summarization runs
- **THEN** AWS credentials are resolved from the environment or the configured profile at that time and no credential is written to settings

#### Scenario: Signing matches the AWS known-answer vectors
- **WHEN** signing a known reference request with a fixed key, date, region, and service
- **THEN** the derived signing key and the Authorization signature match the published AWS SigV4 known-answer vectors

### Requirement: Self-healing settings migration for Bedrock SigV4
Loading summarization settings SHALL repair an older on-disk configuration that points a Claude model at a Bedrock endpoint through a non-SigV4 provider family, because neither the OpenAI path nor a Bedrock bearer token authenticates for Claude on Bedrock from this app. The repair SHALL set the provider family to the Bedrock runtime SigV4 provider, set the endpoint to `https://bedrock-runtime.<region>.amazonaws.com` preserving the region from the old host, and point a non-profile key reference at the default AWS profile, leaving any other configuration untouched. The repair SHALL NOT require a manual step.

#### Scenario: Older Claude-on-Bedrock file self-heals on load
- **WHEN** a settings file has a non-SigV4 provider family, a Bedrock endpoint, and an Anthropic (Claude) model
- **THEN** loading it yields the Bedrock runtime SigV4 provider family, the `https://bedrock-runtime.<region>.amazonaws.com` endpoint, and the default AWS profile reference, with the model and other fields unchanged

#### Scenario: An already-configured AWS profile is preserved
- **WHEN** a migrated settings file already carries an AWS profile key reference
- **THEN** loading it keeps that profile rather than overwriting it with the default

#### Scenario: OpenAI model on Bedrock is left unchanged
- **WHEN** a settings file has the OpenAI-compatible family, a Bedrock endpoint, and an OpenAI-family model
- **THEN** loading it leaves the provider family, endpoint, and model unchanged

#### Scenario: Non-Bedrock endpoint is left unchanged
- **WHEN** a settings file targets a non-Bedrock endpoint
- **THEN** loading it leaves the provider family and endpoint unchanged
