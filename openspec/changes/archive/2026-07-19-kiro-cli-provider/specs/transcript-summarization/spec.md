## MODIFIED Requirements

### Requirement: Provider families and endpoints
Steno SHALL support an OpenAI-compatible provider (for OpenAI, OpenRouter, and any custom OpenAI-compatible endpoint), an Anthropic Messages provider, an Amazon Bedrock runtime provider that signs requests with AWS SigV4, and a local kiro-cli provider that delegates to the kiro-cli command-line tool for both authentication and model access. The Bedrock runtime SigV4 provider SHALL be the default path for Claude models on AWS Bedrock, because a bearer token does not authenticate for Claude on Bedrock from this app. The local kiro-cli provider SHALL be available as an alternative that requires no stored key, because kiro-cli owns its own login. The provider family, endpoint base URL, and model SHALL be configuration, not code.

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

#### Scenario: Local kiro-cli provider summarizes without a stored key
- **WHEN** the kiro-cli provider is selected and the kiro-cli tool is installed and signed in
- **THEN** Steno runs kiro-cli with the summarization prompt and returns a structured meeting summary, with no secret stored in settings

### Requirement: Provider authentication and key handling
Steno SHALL authenticate to a provider either with a bearer token (read from the environment or the macOS Keychain) for the OpenAI-compatible and Anthropic Messages providers, or with AWS SigV4 request signing for the Bedrock runtime provider, using AWS credentials resolved at call time from the environment or a named AWS profile. For the local kiro-cli provider, Steno SHALL delegate authentication entirely to kiro-cli's own login and SHALL store no credential of any kind for it. Steno SHALL NOT persist any secret or long-lived credential in the plaintext settings file: the settings SHALL store only a reference (an environment variable name, a Keychain location, an AWS profile name, or a non-secret kiro-cli sentinel), never the secret.

#### Scenario: Bearer token supplied from the environment
- **WHEN** the configured key reference points to an environment variable that holds a bearer token
- **THEN** the provider sends the request with that token as a bearer credential and no token is written to settings

#### Scenario: Bedrock runtime authenticates with SigV4 from an AWS profile
- **WHEN** the key reference is an AWS profile and credentials resolve for it
- **THEN** the Bedrock runtime request is signed with SigV4 and no secret is written to settings

#### Scenario: No usable credentials present
- **WHEN** summarization is enabled but no AWS credentials can be resolved for the configured profile
- **THEN** the pipeline records a failure status that names the missing credentials and writes no summary file

#### Scenario: kiro-cli provider stores no credential
- **WHEN** the kiro-cli provider is selected
- **THEN** the settings file records only a non-secret sentinel reference and Steno relies on kiro-cli's existing login, writing no token or credential

## ADDED Requirements

### Requirement: Local kiro-cli summarization provider
Steno SHALL provide a summarization provider that runs the local kiro-cli command-line tool in non-interactive mode with the shared summarization prompt, strips terminal control sequences from its output, extracts the JSON object, and decodes it into the meeting summary model. The provider SHALL resolve the kiro-cli binary from PATH and fall back to the standard toolbox location, SHALL report a not-configured error when the binary is absent, and SHALL report a no-access error that mentions kiro-cli login when kiro-cli exits nonzero. No token or credential SHALL be included in any error message.

#### Scenario: Runs kiro-cli and decodes the summary
- **WHEN** the kiro-cli binary is present and returns model text containing the summary JSON
- **THEN** the provider returns the decoded meeting summary

#### Scenario: Missing binary reports not configured
- **WHEN** no kiro-cli binary can be found on PATH or at the toolbox location
- **THEN** the provider throws a not-configured error that names kiro-cli and writes no summary

#### Scenario: Nonzero exit reports no access
- **WHEN** kiro-cli exits nonzero, for example because the user is not signed in
- **THEN** the provider throws a no-access error that hints to run kiro-cli login and includes no token

#### Scenario: Terminal control sequences are stripped before decoding
- **WHEN** kiro-cli output wraps the JSON in ANSI escape sequences and carriage returns
- **THEN** the provider removes those sequences and still decodes the summary JSON
