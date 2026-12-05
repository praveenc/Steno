## Why

The default AWS profile was hard-coded to `001`, one person's profile name, in `SummarizationSettings.swift`.
Settings took the profile as free text, so a typo or an expired sign-in only showed up when a summary failed.
Credential resolution also ignored `AWS_CONFIG_FILE` and `AWS_SHARED_CREDENTIALS_FILE`, and read a CRLF file as one line.

## What Changes

- The in-code default profile is `default`, the AWS CLI convention; a settings file that names a profile keeps it.
- Settings lists the profiles found in the AWS config and credentials files in a picker, in place of the text field.
- A configured profile that is not found stays selectable, labeled "(not found)".
- Settings verifies the chosen profile with one signed STS `GetCallerIdentity` call when the page opens and when the choice changes, and shows the account on success or a short reason on failure.
- Credential resolution and discovery honor `AWS_CONFIG_FILE` and `AWS_SHARED_CREDENTIALS_FILE`, and the shared INI parser splits lines on any newline.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `summarization-settings`: Editable AWS profile (picker of discovered profiles, verification, default profile).

## Impact

- `Sources/StenoCore/Summarize/AWSCredentialResolver.swift`, `AWSProfileVerifier.swift` (new), `SummarizationSettings.swift`, `SummarizationSettingsModel.swift`.
- `Sources/StenoCore/Surfaces/SettingsView.swift`, `ProviderSettingsViews.swift`.
- A settings file written before this change keeps its profile; only a file without `awsProfileName` reads as `default`.
