## MODIFIED Requirements

### Requirement: Editable model identifier
The Settings surface SHALL let the user edit the model identifier for the active provider and persist it on commit. An empty submission SHALL be ignored, leaving the current model unchanged. Selecting a different provider SHALL reset the model to the newly selected provider's default.
The default model SHALL be Claude Opus 5.5: `global.anthropic.claude-opus-5-5` for Amazon Bedrock and `claude-opus-5.5` for kiro-cli.
A stored model that is still one of that provider's earlier defaults (`global.anthropic.claude-sonnet-4-6` or `global.anthropic.claude-opus-4-6` for Bedrock, `claude-sonnet-4.6` or `claude-opus-4.6` for kiro-cli) SHALL load as the current default, and any other stored model MUST load unchanged.
The model picker SHALL always list the model the settings hold, even when the provider's list does not include it.

#### Scenario: Editing the model persists it
- **WHEN** the user edits the model identifier in Settings and commits, and the settings are reloaded
- **THEN** the new model identifier is recorded

#### Scenario: An empty model submission is ignored
- **WHEN** the user clears the model field and commits
- **THEN** the model identifier is left unchanged

#### Scenario: An untouched earlier default moves to Opus 5.5
- **WHEN** Steno launches with a kiro-cli settings file whose model is `claude-opus-4.6`, or a Bedrock one whose model is `global.anthropic.claude-opus-4-6`
- **THEN** the model becomes `claude-opus-5.5` or `global.anthropic.claude-opus-5-5`, and the file is written with it

#### Scenario: A chosen model is never changed
- **WHEN** Steno launches with a settings file whose model is one the user chose, such as `claude-opus-4.7`
- **THEN** the model stays `claude-opus-4.7`

#### Scenario: The selected model is always listed
- **WHEN** the settings hold a model the provider's list does not include
- **THEN** the picker lists that model as well as the provider's models

## ADDED Requirements

### Requirement: Live model discovery
When Settings > AI Provider opens, or the provider or AWS profile changes, Steno SHALL list the models the provider offers, off the main actor, and offer them in the Model picker alongside the Custom entry.
For kiro-cli Steno SHALL run `kiro-cli chat --list-models` and read the model id from each model row, skipping every other line.
For Amazon Bedrock Steno SHALL call `ListInferenceProfiles` (`GET https://bedrock.<region>.amazonaws.com/inference-profiles?typeEquals=SYSTEM_DEFINED&maxResults=1000`, following `nextToken`) signed with SigV4 for the configured AWS profile, keep only active Anthropic Claude profiles, and offer one entry per model, preferring the `global.` profile, then the `us.` one.
A list that loaded SHALL be kept for the rest of the app run for that provider and profile; a failed one MUST NOT be kept, so it is tried again.
The Anthropic provider SHALL keep its curated list.

#### Scenario: kiro-cli lists its models
- **WHEN** kiro-cli is the selected provider and `kiro-cli chat --list-models` prints its model table
- **THEN** the picker lists each model id in the order kiro-cli prints them, and no heading or notice line

#### Scenario: Bedrock lists Claude profiles
- **WHEN** Amazon Bedrock is the selected provider and `ListInferenceProfiles` returns profiles across pages, for several model providers and geographic prefixes
- **THEN** the picker lists one entry per Claude model, using its `global.` profile where one exists, and no other provider's model

#### Scenario: A profile change reloads the list
- **WHEN** the user changes the AWS profile with Bedrock selected
- **THEN** the picker shows the built-in list until the list for the new profile loads

### Requirement: Built-in model list fallback
Steno SHALL carry a built-in model list for Amazon Bedrock and for kiro-cli, with Claude Opus 5.5 first, followed by Sonnet 5.5, Opus 5, Sonnet 5, Opus 4.8, Opus 4.7, and Sonnet 4.6.
The picker SHALL show the built-in list until the live list returns and whenever listing fails.
A failure SHALL add the footnote "Couldn't load models: " and a short reason under the picker, and MUST NOT block choosing a listed or custom model.

#### Scenario: Listing fails
- **WHEN** the live list fails, for example because kiro-cli is missing or the AWS profile lacks `bedrock:ListInferenceProfiles`
- **THEN** the picker shows the built-in list and a footnote reading "Couldn't load models:" followed by the reason

#### Scenario: Before the list returns
- **WHEN** Settings > AI Provider opens and the live list has not returned yet
- **THEN** the picker shows the built-in list with no footnote
