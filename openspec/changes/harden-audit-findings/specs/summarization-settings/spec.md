## MODIFIED Requirements

### Requirement: Provider key entry and secure storage
The Settings surface SHALL let the user enter or paste a provider key and store it in the macOS Keychain, and SHALL NOT write the key to the plaintext settings file. When a key is saved, the persisted settings key reference SHALL point at the Keychain item. The key field SHALL be offered only for providers that authenticate with a bearer or API key; while Amazon Bedrock (SigV4) or the local kiro-cli provider is selected, no key field SHALL be shown, because neither uses one and a pasted secret would otherwise be misread as a profile name.

#### Scenario: Saving a key stores it in the Keychain
- **WHEN** the user enters a provider key in Settings and saves it
- **THEN** the key is written to the Keychain and the settings key reference points at that Keychain item, with no key value written to the settings file

#### Scenario: A saved key is used for summarization
- **WHEN** a key has been saved to the Keychain and a summarization runs
- **THEN** the pipeline resolves the key from the Keychain and authenticates with it

#### Scenario: No key field under Amazon Bedrock
- **WHEN** Amazon Bedrock (SigV4) is the selected provider
- **THEN** Settings and guided setup show the AWS profile source and no key entry field

### Requirement: Removing a stored key
The Settings surface SHALL let the user remove a Keychain-stored key, after which the app SHALL revert the key reference to the active provider's default: the `ANTHROPIC_API_KEY` environment variable for Anthropic, and the remembered AWS profile for Amazon Bedrock. The reference SHALL change only after the Keychain deletion succeeds; when the deletion fails, the reference and the stored key SHALL be left as they were and the failure SHALL be reported, so the UI never claims a key is gone while it is still stored.

#### Scenario: Removing a stored key clears it and reverts the reference
- **WHEN** the user removes the stored key in Settings while Amazon Bedrock is selected
- **THEN** the Keychain item is deleted and the settings key reference reverts to the remembered AWS profile

#### Scenario: Removing a stored key under Anthropic reverts to the environment variable
- **WHEN** the user removes the stored key in Settings while Anthropic is selected
- **THEN** the Keychain item is deleted and the settings key reference reverts to the `ANTHROPIC_API_KEY` environment variable, so Settings shows either that variable or no key configured

#### Scenario: A failed deletion leaves the key referenced
- **WHEN** the Keychain refuses to delete the stored key
- **THEN** the key reference still points at the Keychain item, Settings still shows the key as stored, and a failure message is surfaced
