## MODIFIED Requirements

### Requirement: Summarization setup step
The setup flow SHALL let the user choose how summaries are produced (off, manual, or automatic), choose the provider (Amazon Bedrock signed with SigV4, Anthropic with an API key, or the local kiro-cli login), and, for Amazon Bedrock and Anthropic, store a provider key in the Keychain or keep an already-resolved key source.
It SHALL reuse the same persisted settings and secure key storage as the Settings surface and SHALL NOT display any secret value.
Selecting kiro-cli SHALL require no key.

#### Scenario: Choosing a mode persists
- **WHEN** the user picks a summarization mode in setup and finishes
- **THEN** that mode is recorded in the settings file

#### Scenario: Saving a key in setup stores it in the Keychain
- **WHEN** the user enters a provider key in the summaries step
- **THEN** the key is written to the Keychain and no key value is written to the settings file

#### Scenario: Selecting kiro-cli needs no key
- **WHEN** the user selects the local kiro-cli provider in setup
- **THEN** the step requires no key entry

#### Scenario: Selecting Anthropic in setup offers key entry
- **WHEN** the user selects Anthropic in the summaries step
- **THEN** the step shows the key source and the key entry field, and a saved key is stored in the Keychain and referenced by the Anthropic configuration
