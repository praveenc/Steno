## Context
Settings exposes provider selection (Amazon Bedrock SigV4 or the local kiro-cli)
and Keychain key management, but the model and the Bedrock AWS profile are not
editable in the app. The AWS profile flows through `keyReference =
.awsProfile(name)` into the credential resolver; selecting kiro-cli replaces the
key reference with the kiro-cli sentinel and loses the profile.

## Goals
- Edit the model identifier for the active provider from Settings.
- Edit the Bedrock AWS profile from Settings, and remember it across a switch to
  kiro-cli and back.
- Keep endpoint, authentication scheme, and reasoning editing out of scope.

## Decisions
- A new persisted `awsProfileName` field is the single source of truth for the
  chosen profile. When Bedrock is active, `keyReference` is kept as
  `.awsProfile(awsProfileName)`. Selecting kiro-cli leaves `awsProfileName`
  intact; selecting Bedrock again restores `keyReference` from it.
- An empty profile means the default or environment profile (the resolver
  already treats an empty name that way). An empty model on commit is ignored so
  the model is never cleared to a value that would break signing.
- Text fields use local draft state committed explicitly (on submit), matching
  the existing provider-key field, so a keystroke does not persist and a
  half-typed value does not reach the provider.

## Risks
- `awsProfileName` and `keyReference` can drift. The model keeps them in sync on
  every profile edit and on provider selection: the field is the source of truth
  and `keyReference` is the active pointer derived from it for the Bedrock path.
