# summarization-settings Specification

## Purpose
TBD - created by archiving change provider-key-settings. Update Purpose after archive.
## Requirements
### Requirement: Provider key entry and secure storage
The Settings surface SHALL let the user enter or paste a provider key and store it in the macOS Keychain, and SHALL NOT write the key to the plaintext settings file. When a key is saved, the persisted settings key reference SHALL point at the Keychain item.

#### Scenario: Saving a key stores it in the Keychain
- **WHEN** the user enters a provider key in Settings and saves it
- **THEN** the key is written to the Keychain and the settings key reference points at that Keychain item, with no key value written to the settings file

#### Scenario: A saved key is used for summarization
- **WHEN** a key has been saved to the Keychain and a summarization runs
- **THEN** the pipeline resolves the key from the Keychain and authenticates with it

### Requirement: Removing a stored key
The Settings surface SHALL let the user remove a Keychain-stored key, after which the app SHALL revert to resolving the key from the default environment variable.

#### Scenario: Removing a stored key clears it and reverts the reference
- **WHEN** the user removes the stored key in Settings
- **THEN** the Keychain item is deleted and the settings key reference reverts to the default environment variable

### Requirement: Active key source visibility
The Settings surface SHALL show which key source is active (Keychain, a named environment variable, or none) without displaying the secret value.

#### Scenario: Shows the Keychain as the source
- **WHEN** a key is stored in the Keychain
- **THEN** Settings indicates the key comes from the Keychain and shows no secret value

#### Scenario: Shows the environment variable as the source
- **WHEN** no Keychain key is stored and the configured environment variable holds a token
- **THEN** Settings indicates the key comes from that named environment variable and shows no secret value

#### Scenario: Shows not configured
- **WHEN** neither a Keychain key nor the environment variable provides a token
- **THEN** Settings indicates no key is configured

### Requirement: Summarization controls
The Settings surface SHALL let the user enable or disable summarization and enable or disable automatic summarization on session end, persisting both to the settings file.

#### Scenario: Toggling enablement persists
- **WHEN** the user toggles summarization off and the settings are reloaded
- **THEN** summarization is recorded as disabled

#### Scenario: Toggling automatic-on-end persists
- **WHEN** the user toggles automatic summarization on session end off and the settings are reloaded
- **THEN** automatic summarization on session end is recorded as disabled

### Requirement: Read-only provider configuration display
The Settings surface SHALL display the active provider family, endpoint, model, and reasoning effort as read-only values, so the user can see how summaries will be produced while richer editing remains deferred to onboarding-setup.

#### Scenario: Displays the active provider configuration
- **WHEN** the user opens Settings
- **THEN** the active provider family, endpoint, model, and reasoning effort are shown as read-only values

### Requirement: Keychain secret store write and delete
Steno SHALL provide a Keychain-backed secret store that can write, read, and delete a generic-password item, so the app can manage the provider key without external tools.

#### Scenario: Writing then reading a secret returns the value
- **WHEN** a secret is written for a service and account and then read back
- **THEN** the stored value is returned

#### Scenario: Deleting a secret removes it
- **WHEN** a stored secret is deleted and then read
- **THEN** no value is returned

### Requirement: Active provider display name
The Settings surface SHALL show a friendly name for the active provider, derived
from the configured endpoint, so the user can see which provider will be used.

#### Scenario: Bedrock endpoint reads as Amazon Bedrock
- **WHEN** the configured endpoint is the Bedrock Mantle endpoint
- **THEN** Settings shows the provider as Amazon Bedrock

#### Scenario: Provider name follows the endpoint
- **WHEN** the configured endpoint host changes to another known provider
- **THEN** Settings shows that provider's name

