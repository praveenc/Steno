## Context

- `AWSCredentialResolver` already parses `~/.aws/config` and `~/.aws/credentials` with `parseINI` and resolves static keys or a `credential_process`.
- `AWSSigV4` signs Bedrock requests; `HTTPTransport` is the network seam the providers use.
- Settings showed a free `TextField` for the profile, committed on Return.

## Goals / Non-Goals

**Goals:**

- No personal value in code.
- Pick a profile that exists, and see whether it signs in before a meeting ends.
- A simple async API another change (live model discovery) can call.

**Non-Goals:**

- SSO token cache resolution, `source_profile` role chaining, or any credential source the resolver does not already support.
- Verifying from guided setup.

## Decisions

### Reuse the resolver's parser for discovery

`AWSCredentialResolver.profileNames(configText:credentialsText:)` reads section names through `parseINI` and `profileName(section:inConfig:)`, the same mapping resolution now uses, so a profile the picker lists is a profile resolution finds.
In the config file only `[default]` and `[profile NAME]` are profiles (an `[sso-session NAME]` is not); in the credentials file every section is.
Values are never read for discovery.

### Verify with STS GetCallerIdentity

`AWSProfileVerifier.verify(profile:region:) async -> Result<String, Failure>` resolves credentials, then POSTs `Action=GetCallerIdentity&Version=2011-06-15` to `https://sts.<region>.amazonaws.com/`, signed for service `sts`, with the region taken from the Bedrock endpoint.
GetCallerIdentity needs no IAM permission, so success means only that the credentials are valid.
The STS call has a 15 second bound; credential resolution keeps its own `SubprocessRunner` bound.
Failure reasons are short: "No credentials for this profile", the resolver's credential_process message (which already drops helper output), "AWS rejected the credentials (CODE)", or "AWS did not answer in time".

### Latest check wins

`SummarizationSettingsModel.verifyAWSProfile()` counts checks; a result for an older check is dropped, so a slow `credential_process` for a profile the user moved off cannot overwrite the newer answer.
The view runs `refreshAWSProfiles()` and `verifyAWSProfile()` in a `.task` keyed by the profile name, which runs when the row appears and on every change.

### Default without migration

Only the in-code default changes, to `SummarizationSettings.defaultAWSProfile = "default"`.
The lenient decoder takes a stored `awsProfileName` as is, so the owner's file with `001` keeps working with no migration step.

## Risks / Trade-offs

- A profile that needs SSO cache resolution reads as failed, which matches what summarization would do with it today.
- The check runs each time Settings opens on the AI Provider page; a `credential_process` that prompts would prompt then.
