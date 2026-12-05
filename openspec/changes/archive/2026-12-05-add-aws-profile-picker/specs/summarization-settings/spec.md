## MODIFIED Requirements

### Requirement: Editable AWS profile
The Settings surface SHALL let the user choose the AWS profile used by the Amazon Bedrock (SigV4) provider from the profiles found in the AWS config file (`[default]` and `[profile NAME]` sections) and the AWS credentials file (`[NAME]` sections), honoring `AWS_CONFIG_FILE` and `AWS_SHARED_CREDENTIALS_FILE`, and persist the choice. The list SHALL be unique and sorted, with `default` first when present, and discovery SHALL read only section names, never a value. A configured profile that is not among them SHALL stay selected and selectable, marked as not found. The chosen profile SHALL be remembered so that selecting the local kiro-cli provider and then selecting Amazon Bedrock again restores the profile rather than resetting it to the default. An empty profile SHALL mean the default or environment-provided AWS profile. The built-in default profile SHALL be `default`, and a settings file that already names a profile SHALL keep it.

The Settings surface SHALL verify the chosen profile when the AI Provider page opens with Amazon Bedrock selected and whenever the choice changes, by resolving its credentials and making one SigV4-signed STS `GetCallerIdentity` call in the Bedrock endpoint's region, without blocking the main thread. It SHALL show progress while checking, a verified mark with the account on success, and a short reason on failure that contains no secret. Only the most recent check SHALL set the shown result.

#### Scenario: Profiles are listed from the config and credentials files
- **WHEN** the AWS config file has `[default]` and `[profile dev]` and the credentials file has `[ci]`, and the user opens the profile picker
- **THEN** the picker lists `default`, `ci`, and `dev`, in that order

#### Scenario: Editing the AWS profile persists it
- **WHEN** the user picks an AWS profile in Settings, and the settings are reloaded
- **THEN** the new AWS profile is recorded and used to resolve credentials for signing

#### Scenario: A verified profile shows the check
- **WHEN** the chosen profile's credentials resolve and STS answers GetCallerIdentity
- **THEN** Settings shows a green check, "Verified", and the account id

#### Scenario: A failing profile shows the reason
- **WHEN** the chosen profile has no credentials, its credential_process fails, STS rejects the credentials, or STS does not answer in time
- **THEN** Settings shows a warning mark with a short reason, such as the STS error code

#### Scenario: A set but missing profile stays selectable
- **WHEN** the settings name a profile that neither AWS file defines
- **THEN** the picker shows that profile selected and marked "(not found)", alongside the discovered profiles

#### Scenario: The default profile is the AWS CLI default
- **WHEN** no settings file exists, or the file has no AWS profile
- **THEN** the AWS profile is `default`, while a file that names a profile, such as `001`, keeps it

#### Scenario: The AWS profile is preserved across a provider switch
- **WHEN** the user has set an AWS profile, selects the local kiro-cli provider, and then selects Amazon Bedrock again
- **THEN** the previously set AWS profile is restored

#### Scenario: An empty AWS profile means the default profile
- **WHEN** the stored AWS profile is empty
- **THEN** credentials resolve from the default or environment-provided AWS profile
