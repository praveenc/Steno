## MODIFIED Requirements

### Requirement: Summarization configuration and defaults
Steno SHALL persist summarization settings (enablement, provider family, endpoint base URL, model, reasoning effort, key reference, automatic-on-end, minimum transcript length, and the summaries directory) with safe defaults, so that summarization can run before a dedicated settings UI exists. The defaults SHALL be the Amazon Bedrock runtime endpoint in us-west-2 (`https://bedrock-runtime.us-west-2.amazonaws.com`) with the Bedrock runtime SigV4 provider family, model `global.anthropic.claude-opus-5-5` at high reasoning effort, and an AWS profile key reference. A settings file that is absent SHALL yield the defaults. A settings file that exists but cannot be read or decoded SHALL yield the defaults with summarization disabled, so a damaged file can never re-enable automatic transmission that the user had turned off.

#### Scenario: Defaults apply on first use
- **WHEN** no summarization settings file exists
- **THEN** Steno uses the built-in defaults (Bedrock runtime SigV4 provider, us-west-2, `https://bedrock-runtime.us-west-2.amazonaws.com`, `global.anthropic.claude-opus-5-5`, high reasoning effort, AWS profile reference) and does not fail

#### Scenario: A damaged settings file fails closed
- **WHEN** the settings file exists but is not valid JSON for the settings shape
- **THEN** Steno loads the defaults with summarization disabled, calls no provider, and does not overwrite the damaged file

#### Scenario: Disabled by configuration
- **WHEN** summarization is disabled in settings
- **THEN** the pipeline does not call any provider and writes no summary file
