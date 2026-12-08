## ADDED Requirements

### Requirement: OpenRouter provider selection
The provider picker SHALL offer OpenRouter (API key) alongside Amazon Bedrock, Anthropic, and kiro-cli.
Selecting OpenRouter SHALL set the OpenRouter family, the `https://openrouter.ai/api/v1` endpoint, bearer authentication, the default model `openrouter/free`, and a key reference to the stored OpenRouter Keychain key when one is present and otherwise to the `OPENROUTER_API_KEY` environment variable, and SHALL persist them together.
The picker SHALL read back OpenRouter as the selected provider when the settings hold the OpenRouter family.

#### Scenario: Selecting OpenRouter
- **WHEN** the user selects OpenRouter with no stored OpenRouter key
- **THEN** the settings hold the OpenRouter family and endpoint, model `openrouter/free`, and a key reference to `OPENROUTER_API_KEY`, and they survive a reload

#### Scenario: OpenRouter reads back
- **WHEN** the settings hold the OpenRouter family
- **THEN** the picker shows OpenRouter as the selected provider

### Requirement: Keys stored per provider
Each provider that takes an API key SHALL store it in its own Keychain item: Anthropic in account `provider-key` and OpenRouter in account `openrouter-key`, both under service `dev.steno.Steno`.
Saving or removing a key SHALL act only on the active provider's item.

#### Scenario: Keys do not overwrite each other
- **WHEN** the user saves an Anthropic key, selects OpenRouter, and saves an OpenRouter key
- **THEN** both keys stay stored, and selecting Anthropic again points at the Anthropic key

### Requirement: OpenRouter model list and free filter
With OpenRouter selected, the model list SHALL load live from `GET <endpoint>/models` and SHALL fall back to a built-in list headed by `openrouter/free` when the call fails.
A model SHALL count as free when its id ends in `:free` or is `openrouter/free`.
Settings SHALL offer a "Free models only" toggle, persisted in the settings file and off by default, that limits the list to free models.
The configured model SHALL stay listed even when the filter would hide it.

#### Scenario: Free filter on
- **WHEN** the live list holds `openrouter/free`, `meta-llama/llama-4:free`, and `anthropic/claude-sonnet-5` and the filter is on
- **THEN** the picker lists `openrouter/free` and `meta-llama/llama-4:free` only, plus the configured model if it is neither

#### Scenario: Listing fails
- **WHEN** the models call fails
- **THEN** the picker shows the built-in list and the reason

## MODIFIED Requirements

### Requirement: Provider selection
The Settings surface SHALL let the user select the summarization provider among Amazon Bedrock (signed with SigV4), Anthropic (authenticated with an API key against the Anthropic Messages API), OpenRouter (authenticated with an API key), and the local kiro-cli login, with Amazon Bedrock as the default.
Selecting a provider SHALL set its family, endpoint, authentication scheme, default model, and key reference together and persist them, so no provider is ever left with another provider's endpoint or credential pointer.
Selecting Anthropic SHALL set the Anthropic Messages family, the `https://api.anthropic.com/v1` endpoint, the `x-api-key` authentication scheme, and a default Claude model, and SHALL point the key reference at the stored Keychain key when one is present and otherwise at the `ANTHROPIC_API_KEY` environment variable.
Selecting the kiro-cli provider SHALL require no key or credential entry.
The picker SHALL report the configured provider when it is Amazon Bedrock, Anthropic, OpenRouter, or kiro-cli; any other configured family SHALL read as Amazon Bedrock so the picker always shows a valid selection.
The selection SHALL persist to the settings file and take effect on the next summarization.

#### Scenario: Amazon Bedrock is the default provider
- **WHEN** the user has never changed the provider
- **THEN** Settings shows Amazon Bedrock (SigV4) as the active provider

#### Scenario: Selecting kiro-cli requires no key
- **WHEN** the user selects the local kiro-cli provider
- **THEN** the selection persists and Settings requires no key entry for it

#### Scenario: Selecting Bedrock restores the SigV4 default
- **WHEN** the user selects Amazon Bedrock after having selected kiro-cli
- **THEN** the settings return to the SigV4 Bedrock runtime provider and its default endpoint and model

#### Scenario: Selecting Anthropic configures the Messages API with an API key
- **WHEN** the user selects Anthropic
- **THEN** the settings hold the Anthropic Messages family, the `https://api.anthropic.com/v1` endpoint, the `x-api-key` authentication scheme, the default Claude model, and a key reference to the Keychain key if one is stored or otherwise to the `ANTHROPIC_API_KEY` environment variable, and the selection survives a reload

#### Scenario: Anthropic reads back as the selected provider
- **WHEN** the settings hold the Anthropic Messages family
- **THEN** the picker shows Anthropic as the selected provider rather than Amazon Bedrock

#### Scenario: A saved key is used by the Anthropic provider
- **WHEN** Anthropic is selected, a key has been saved to the Keychain, and a summarization runs
- **THEN** the request is sent to the Anthropic Messages endpoint with that key in the `x-api-key` header and no key value is written to the settings file

#### Scenario: Switching to Anthropic and back preserves the AWS profile
- **WHEN** the user has set an AWS profile, selects Anthropic, and then selects Amazon Bedrock again
- **THEN** the previously set AWS profile is restored
