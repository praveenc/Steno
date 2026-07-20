## Why
The Settings surface shows the provider endpoint, model, and reasoning effort as
read-only values, and the AWS profile used for Bedrock signing is fixed to a
default. Changing the model, or pointing Steno at a different AWS profile,
requires hand-editing the settings JSON today, which the app otherwise
discourages.

## What Changes
- The model identifier becomes editable in Settings for the active provider and
  persists on commit. An empty submission is ignored so the model is never
  cleared. Switching provider still resets the model to the newly selected
  provider's default.
- The AWS profile used by the Amazon Bedrock (SigV4) provider becomes editable
  in Settings. The chosen profile is remembered in a new setting so selecting the
  local kiro-cli provider and then Amazon Bedrock again restores it instead of
  resetting to the default. An empty profile means the default or
  environment-provided AWS profile.
- The read-only provider display keeps the endpoint and reasoning effort
  read-only; richer endpoint and authentication editing stay deferred.

## Impact
- Affected specs: summarization-settings
- Affected code: SummarizationSettings (a remembered awsProfileName field, its
  default, lenient decode, and use in normalization), SummarizationSettingsModel
  (profile and model getters and setters, provider selection restores the
  remembered profile), SettingsView (editable profile and model fields).
