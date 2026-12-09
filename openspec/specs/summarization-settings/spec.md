# summarization-settings Specification

## Purpose
The summarization-settings capability defines the AI Provider part of Settings, where the user configures how meetings are summarized.
It covers choosing the provider, model, and AWS profile, choosing the summarization mode, and entering, storing, and removing a provider key in the macOS Keychain without writing the secret to the settings file.
It also defines what Settings shows about the active configuration and key source, and how the Settings page is composed.
## Requirements
### Requirement: Provider key entry and secure storage
The Settings surface SHALL let the user enter or paste a provider key and store it in the macOS Keychain, and SHALL NOT write the key to the plaintext settings file.
When a key is saved, the persisted settings key reference SHALL point at the Keychain item.

#### Scenario: Saving a key stores it in the Keychain
- **WHEN** the user enters a provider key in Settings and saves it
- **THEN** the key is written to the Keychain and the settings key reference points at that Keychain item, with no key value written to the settings file

#### Scenario: A saved key is used for summarization
- **WHEN** a key has been saved to the Keychain and a summarization runs
- **THEN** the pipeline resolves the key from the Keychain and authenticates with it

### Requirement: Key field only for key-based providers
The key field SHALL be offered only for providers that authenticate with a bearer or API key.
While Amazon Bedrock (SigV4) or the local kiro-cli provider is selected, no key field SHALL be shown, because neither uses one and a pasted secret would otherwise be misread as a profile name.

#### Scenario: No key field under Amazon Bedrock
- **WHEN** Amazon Bedrock (SigV4) is the selected provider
- **THEN** Settings and guided setup show the AWS profile source and no key entry field

### Requirement: Removing a stored key
The Settings surface SHALL let the user remove a Keychain-stored key, after which the app SHALL revert the key reference to the active provider's default: the `ANTHROPIC_API_KEY` environment variable for Anthropic, and the remembered AWS profile for Amazon Bedrock.

#### Scenario: Removing a stored key clears it and reverts the reference
- **WHEN** the user removes the stored key in Settings while Amazon Bedrock is selected
- **THEN** the Keychain item is deleted and the settings key reference reverts to the remembered AWS profile

#### Scenario: Removing a stored key under Anthropic reverts to the environment variable
- **WHEN** the user removes the stored key in Settings while Anthropic is selected
- **THEN** the Keychain item is deleted and the settings key reference reverts to the `ANTHROPIC_API_KEY` environment variable, so Settings shows either that variable or no key configured

### Requirement: Key removal only after deletion succeeds
The key reference SHALL change only after the Keychain deletion succeeds.
When the deletion fails, the reference and the stored key SHALL be left as they were and the failure SHALL be reported, so the UI never claims a key is gone while it is still stored.

#### Scenario: A failed deletion leaves the key referenced
- **WHEN** the Keychain refuses to delete the stored key
- **THEN** the key reference still points at the Keychain item, Settings still shows the key as stored, and a failure message is surfaced

### Requirement: Active key source visibility
The Settings surface SHALL show which key source is active (Keychain, a named environment variable, an AWS profile, the local kiro-cli login, or none) without displaying any secret value.

#### Scenario: Shows the Keychain as the source
- **WHEN** a key is stored in the Keychain
- **THEN** Settings indicates the key comes from the Keychain and shows no secret value

#### Scenario: Shows the environment variable as the source
- **WHEN** no Keychain key is stored and the configured environment variable holds a token
- **THEN** Settings indicates the key comes from that named environment variable and shows no secret value

#### Scenario: Shows the kiro-cli local login as the source
- **WHEN** the local kiro-cli provider is selected
- **THEN** Settings indicates authentication comes from the local kiro-cli login and shows no secret value

#### Scenario: Shows not configured
- **WHEN** neither a Keychain key nor the environment variable provides a token
- **THEN** Settings indicates no key is configured

### Requirement: Summarization controls
The Settings surface SHALL let the user choose how summaries are produced through a single control offering three modes: off (never summarize), manual (summarize only on demand from the meeting list), and automatic (summarize every meeting when it ends).
The choice SHALL persist to the settings file as the underlying enablement and automatic-on-end values.
In manual mode Steno SHALL NOT summarize any meeting without a user action, including at launch.

#### Scenario: Toggling enablement persists
- **WHEN** the user toggles summarization off and the settings are reloaded
- **THEN** summarization is recorded as disabled

#### Scenario: Toggling automatic-on-end persists
- **WHEN** the user toggles automatic summarization on session end off and the settings are reloaded
- **THEN** automatic summarization on session end is recorded as disabled

#### Scenario: Off mode disables summarization
- **WHEN** the user selects the off mode and the settings are reloaded
- **THEN** summarization is recorded as disabled

#### Scenario: Manual mode summarizes on demand only
- **WHEN** the user selects the manual mode and the settings are reloaded
- **THEN** summarization is recorded as enabled and automatic summarization on session end is recorded as disabled

#### Scenario: Manual mode never summarizes without a user action
- **WHEN** summarization is in manual mode and Steno launches or a meeting ends
- **THEN** Steno summarizes nothing until the user asks for a summary

#### Scenario: Automatic mode summarizes on session end
- **WHEN** the user selects the automatic mode and the settings are reloaded
- **THEN** summarization is recorded as enabled and automatic summarization on session end is recorded as enabled

### Requirement: Off mode withholds Summarize controls
In off mode every Summarize control (the meeting row's Summarize button and context menu item, Re-summarize, the row's accessibility actions, the capture popover's Summarize, and the menu bar's Summarize Last Transcript) SHALL be disabled or withheld, with help text saying summaries are off in Settings.
Opening an existing summary SHALL keep working in off mode.

#### Scenario: Off mode disables the Summarize controls
- **WHEN** summarization is off
- **THEN** every Summarize and Re-summarize control is disabled with help text saying summaries are off, and Open Summary still opens an existing note

### Requirement: Summarization settings write-back at launch
When loading changes a stored value (such as moving a provider's previous default model to the current one), Steno SHALL write the settings file at launch, so the file says what Steno uses.
A file that does not decode SHALL be left as it is, since loading it turns summarization off and keeps it for inspection.

#### Scenario: A migrated model is written back
- **WHEN** Steno launches with a settings file whose model is a provider's previous default
- **THEN** the file holds the current default model that Settings shows and summaries use

#### Scenario: A damaged settings file is kept
- **WHEN** Steno launches with a summarization settings file that does not decode
- **THEN** summarization is off and the file is left byte for byte as it was

### Requirement: Read-only provider configuration display
The Settings surface SHALL display the active endpoint and reasoning effort as read-only values, so the user can see how summaries will be produced while endpoint and authentication editing remain deferred. The model identifier is editable, covered by the editable model requirement.
The reasoning effort SHALL be shown only when the configured provider family sends it with its request, and MUST be hidden otherwise, so the display never describes a setting with no effect.

#### Scenario: Displays the active provider configuration
- **WHEN** the user opens Settings and the configured provider sends the reasoning effort
- **THEN** the active endpoint and reasoning effort are shown as read-only values

#### Scenario: Hides the reasoning effort for a provider that does not send it
- **WHEN** the user opens Settings and the configured provider is Amazon Bedrock (SigV4), Anthropic (API key), or Kiro CLI (local login)
- **THEN** the active endpoint is shown as a read-only value and no reasoning effort is shown

### Requirement: Keychain secret store write and delete
Steno SHALL provide a Keychain-backed secret store that can write, read, and delete a generic-password item, so the app can manage the provider key without external tools.

#### Scenario: Writing then reading a secret returns the value
- **WHEN** a secret is written for a service and account and then read back
- **THEN** the stored value is returned

#### Scenario: Deleting a secret removes it
- **WHEN** a stored secret is deleted and then read
- **THEN** no value is returned

### Requirement: Active provider display name
The Settings surface SHALL show the active provider by name, so the user can see which provider will be used.
The name SHALL be the provider picker's label for the selected family: Amazon Bedrock (SigV4), Anthropic (API key), or Kiro CLI (local login).

#### Scenario: Bedrock endpoint reads as Amazon Bedrock
- **WHEN** the configured provider is Amazon Bedrock signed with SigV4
- **THEN** the Settings provider picker shows Amazon Bedrock (SigV4)

#### Scenario: Provider name follows the endpoint
- **WHEN** the user selects Anthropic, which sets the Anthropic Messages endpoint
- **THEN** the Settings provider picker shows Anthropic (API key)

#### Scenario: kiro-cli provider reads as Kiro CLI
- **WHEN** the local kiro-cli provider is selected
- **THEN** the Settings provider picker shows Kiro CLI (local login)

### Requirement: Provider selection
The Settings surface SHALL let the user select the summarization provider among Amazon Bedrock (signed with SigV4), Anthropic (authenticated with an API key against the Anthropic Messages API), OpenRouter (authenticated with an API key), and the local kiro-cli login, with Amazon Bedrock as the default.
The selection SHALL persist to the settings file and take effect on the next summarization.

#### Scenario: Amazon Bedrock is the default provider
- **WHEN** the user has never changed the provider
- **THEN** Settings shows Amazon Bedrock (SigV4) as the active provider

#### Scenario: Selecting Bedrock restores the SigV4 default
- **WHEN** the user selects Amazon Bedrock after having selected kiro-cli
- **THEN** the settings return to the SigV4 Bedrock runtime provider and its default endpoint and model

### Requirement: Provider selection sets the whole configuration
Selecting a provider SHALL set its family, endpoint, authentication scheme, default model, and key reference together and persist them, so no provider is ever left with another provider's endpoint or credential pointer.
Selecting the kiro-cli provider SHALL require no key or credential entry.

#### Scenario: Selecting kiro-cli requires no key
- **WHEN** the user selects the local kiro-cli provider
- **THEN** the selection persists and Settings requires no key entry for it

### Requirement: Provider picker reads back the configured provider
The picker SHALL report the configured provider when it is Amazon Bedrock, Anthropic, OpenRouter, or kiro-cli.
Any other configured family SHALL read as Amazon Bedrock so the picker always shows a valid selection.

#### Scenario: Anthropic reads back as the selected provider
- **WHEN** the settings hold the Anthropic Messages family
- **THEN** the picker shows Anthropic as the selected provider rather than Amazon Bedrock

### Requirement: Anthropic provider selection
Selecting Anthropic SHALL set the Anthropic Messages family, the `https://api.anthropic.com/v1` endpoint, the `x-api-key` authentication scheme, and a default Claude model.
Selecting Anthropic SHALL point the key reference at the stored Keychain key when one is present and otherwise at the `ANTHROPIC_API_KEY` environment variable.

#### Scenario: Selecting Anthropic configures the Messages API with an API key
- **WHEN** the user selects Anthropic
- **THEN** the settings hold the Anthropic Messages family, the `https://api.anthropic.com/v1` endpoint, the `x-api-key` authentication scheme, the default Claude model, and a key reference to the Keychain key if one is stored or otherwise to the `ANTHROPIC_API_KEY` environment variable, and the selection survives a reload

#### Scenario: A saved key is used by the Anthropic provider
- **WHEN** Anthropic is selected, a key has been saved to the Keychain, and a summarization runs
- **THEN** the request is sent to the Anthropic Messages endpoint with that key in the `x-api-key` header and no key value is written to the settings file

#### Scenario: Switching to Anthropic and back preserves the AWS profile
- **WHEN** the user has set an AWS profile, selects Anthropic, and then selects Amazon Bedrock again
- **THEN** the previously set AWS profile is restored

### Requirement: Editable model identifier
The Settings surface SHALL let the user edit the model identifier for the active provider and persist it on commit.
An empty submission SHALL be ignored, leaving the current model unchanged.
Selecting a different provider SHALL reset the model to the newly selected provider's default.
The model picker SHALL always list the model the settings hold, even when the provider's list does not include it.

#### Scenario: Editing the model persists it
- **WHEN** the user edits the model identifier in Settings and commits, and the settings are reloaded
- **THEN** the new model identifier is recorded

#### Scenario: An empty model submission is ignored
- **WHEN** the user clears the model field and commits
- **THEN** the model identifier is left unchanged

#### Scenario: The selected model is always listed
- **WHEN** the settings hold a model the provider's list does not include
- **THEN** the picker lists that model as well as the provider's models

### Requirement: Default model and earlier-default migration
The default model SHALL be Claude Opus 5.5: `global.anthropic.claude-opus-5-5` for Amazon Bedrock and `claude-opus-5.5` for kiro-cli.
A stored model that is still one of that provider's earlier defaults (`global.anthropic.claude-sonnet-4-6` or `global.anthropic.claude-opus-4-6` for Bedrock, `claude-sonnet-4.6` or `claude-opus-4.6` for kiro-cli) SHALL load as the current default.
Any other stored model MUST load unchanged.

#### Scenario: An untouched earlier default moves to Opus 5.5
- **WHEN** Steno launches with a kiro-cli settings file whose model is `claude-opus-4.6`, or a Bedrock one whose model is `global.anthropic.claude-opus-4-6`
- **THEN** the model becomes `claude-opus-5.5` or `global.anthropic.claude-opus-5-5`, and the file is written with it

#### Scenario: A chosen model is never changed
- **WHEN** Steno launches with a settings file whose model is one the user chose, such as `claude-opus-4.7`
- **THEN** the model stays `claude-opus-4.7`

### Requirement: Editable AWS profile
The Settings surface SHALL let the user choose the AWS profile used by the Amazon Bedrock (SigV4) provider from the profiles found in the AWS config file (`[default]` and `[profile NAME]` sections) and the AWS credentials file (`[NAME]` sections), honoring `AWS_CONFIG_FILE` and `AWS_SHARED_CREDENTIALS_FILE`, and persist the choice.
An empty profile SHALL mean the default or environment-provided AWS profile.

#### Scenario: Profiles are listed from the config and credentials files
- **WHEN** the AWS config file has `[default]` and `[profile dev]` and the credentials file has `[ci]`, and the user opens the profile picker
- **THEN** the picker lists `default`, `ci`, and `dev`, in that order

#### Scenario: Editing the AWS profile persists it
- **WHEN** the user picks an AWS profile in Settings, and the settings are reloaded
- **THEN** the new AWS profile is recorded and used to resolve credentials for signing

#### Scenario: An empty AWS profile means the default profile
- **WHEN** the stored AWS profile is empty
- **THEN** credentials resolve from the default or environment-provided AWS profile

### Requirement: AWS profile list and default
The profile list SHALL be unique and sorted, with `default` first when present, and discovery SHALL read only section names, never a value.
A configured profile that is not among them SHALL stay selected and selectable, marked as not found.
The built-in default profile SHALL be `default`, and a settings file that already names a profile SHALL keep it.

#### Scenario: A set but missing profile stays selectable
- **WHEN** the settings name a profile that neither AWS file defines
- **THEN** the picker shows that profile selected and marked "(not found)", alongside the discovered profiles

#### Scenario: The default profile is the AWS CLI default
- **WHEN** no settings file exists, or the file has no AWS profile
- **THEN** the AWS profile is `default`, while a file that names a profile, such as `001`, keeps it

### Requirement: AWS profile remembered across provider switches
The chosen profile SHALL be remembered so that selecting the local kiro-cli provider and then selecting Amazon Bedrock again restores the profile rather than resetting it to the default.

#### Scenario: The AWS profile is preserved across a provider switch
- **WHEN** the user has set an AWS profile, selects the local kiro-cli provider, and then selects Amazon Bedrock again
- **THEN** the previously set AWS profile is restored

### Requirement: AWS profile verification
The Settings surface SHALL verify the chosen profile when the AI Provider page opens with Amazon Bedrock selected and whenever the choice changes, by resolving its credentials and making one SigV4-signed STS `GetCallerIdentity` call in the Bedrock endpoint's region, without blocking the main thread.
It SHALL show progress while checking, a verified mark with the account on success, and a short reason on failure that contains no secret.
Only the most recent check SHALL set the shown result.

#### Scenario: A verified profile shows the check
- **WHEN** the chosen profile's credentials resolve and STS answers GetCallerIdentity
- **THEN** Settings shows a green check, "Verified", and the account id

#### Scenario: A failing profile shows the reason
- **WHEN** the chosen profile has no credentials, its credential_process fails, STS rejects the credentials, or STS does not answer in time
- **THEN** Settings shows a warning mark with a short reason, such as the STS error code

### Requirement: Reveal summarization logs
The Settings surface SHALL provide a control that reveals the summarization log
in Finder, so the user can inspect summarization attempts and failures.

#### Scenario: Revealing the log
- **WHEN** the user activates the reveal-logs control in Settings
- **THEN** Steno reveals the summarization log file in Finder, or its containing folder when no log has been written yet

### Requirement: Readable Settings composition
Each Settings section SHALL retain its existing controls while presenting a clear page hierarchy, consistent section rhythm, and a readable maximum content width at large window sizes.
Settings SHALL be a page in the main window's detail column with a section picker for General, AI Provider, and Advanced above one grouped form; the Library sidebar SHALL stay in place, so the window never holds a second navigation rail.

#### Scenario: Settings opens in a wide window
- **WHEN** the user opens any Settings section in a wide main window
- **THEN** the form remains at a readable width and its sections do not stretch controls and helper text across the entire detail pane

#### Scenario: Settings opens at minimum size
- **WHEN** the main window is at its supported minimum size
- **THEN** the section picker and every existing setting remain readable and operable without overlapping labels, fields, or buttons

#### Scenario: User changes Settings category
- **WHEN** the user selects General, AI Provider, or Advanced in the section picker
- **THEN** the selected section is clearly indicated and its existing controls replace the form without opening another window

### Requirement: Settings section contents and layout
General SHALL hold capture, the summary mode, and notes storage; AI Provider SHALL hold the provider, model, credentials, and endpoint details; Advanced SHALL hold the summarization log and the guided setup.
Labels, values, and related actions SHALL remain aligned and visually grouped, with help text in section footers rather than in rows between controls.
Settings SHALL open with no text field focused.

#### Scenario: Each section holds its settings
- **WHEN** the user selects General, AI Provider, or Advanced
- **THEN** General shows capture, the summary mode, and notes storage; AI Provider shows the provider, model, credentials, and endpoint details; Advanced shows the summarization log and the guided setup

#### Scenario: Settings opens without a focused field
- **WHEN** the Settings page appears
- **THEN** no text field has keyboard focus or selected text

### Requirement: Leaving Settings without a Done button
There SHALL be no Done button: selecting a Library item or pressing the sidebar's Settings button again returns to the meeting list.

#### Scenario: User leaves Settings
- **WHEN** the user selects a Library item or presses the sidebar's Settings button while Settings shows
- **THEN** the meeting list shows again

### Requirement: Settings value and action hierarchy
Model identifiers, endpoint values, and profile details SHALL use a technical text treatment that distinguishes them from prose.
Primary, secondary, reset, and destructive actions SHALL use consistent native button emphasis, and removing a stored key SHALL be visually identifiable as destructive without changing its confirmation or behavior.

#### Scenario: Provider configuration is shown
- **WHEN** the user views AI Provider settings
- **THEN** provider identity, technical values, editable fields, key source, and active configuration have a clear visual hierarchy while retaining their existing values and controls

#### Scenario: Related actions are shown
- **WHEN** a Settings section contains choose, reset, save, reveal, or remove actions
- **THEN** each action's visual emphasis reflects its primary, secondary, reset, or destructive role consistently with the other Settings categories

### Requirement: Anthropic model list
The Settings surface SHALL offer a curated list of current Claude models when Anthropic is the selected provider, with the default model listed first, and SHALL keep the Custom entry available for a model identifier that is not listed.

#### Scenario: Anthropic offers its own model list
- **WHEN** Anthropic is the selected provider and the model picker loads
- **THEN** the picker lists the curated Claude models with the default model first, and none of the Bedrock inference-profile identifiers

#### Scenario: Selecting Anthropic resets the model to the Anthropic default
- **WHEN** the user selects Anthropic after having used another provider
- **THEN** the model becomes the Anthropic default and appears as the picker's selection

### Requirement: Saved confirmation
Settings SHALL confirm each saved change in the window, because a change applies and saves at once with no Save button.
A "Saved" mark SHALL show beside the Settings section picker for two seconds after the last change on any tab, and SHALL NOT show when Steno writes a settings file back at launch.
Steno SHALL NOT post a system notification for a settings change.

#### Scenario: A change shows Saved
- **WHEN** the user changes any setting, for example steps the wait or picks a summary mode
- **THEN** "Saved" shows beside the section picker and hides two seconds after the last change

#### Scenario: Launch is quiet
- **WHEN** Steno launches and writes a migrated settings file back
- **THEN** no "Saved" mark shows

### Requirement: Summarizer named in Settings and the capture detail
Settings SHALL name the provider and model that write summaries in the Summaries section, as "Summaries are written by" followed by the provider's name and the model (a curated model by its label, any other by its identifier).
The capture detail view SHALL end with "Summarizing with" and the same provider and model, or "Summaries are off" when summarization is off.
Both SHALL read the settings the summarizer uses.

#### Scenario: The summarizer is named
- **WHEN** summarization uses Kiro CLI with the model claude-opus-5.5
- **THEN** Settings reads "Summaries are written by: Kiro CLI, claude-opus-5.5" and the capture detail reads "Summarizing with Kiro CLI, claude-opus-5.5"

#### Scenario: Summaries off
- **WHEN** summarization is off
- **THEN** the capture detail reads "Summaries are off"

### Requirement: Maximum note length
Steno SHALL persist a maximum note length, the most output tokens a provider may use for one note, with a default of 10240 tokens.
The value MUST stay between 1024 and 65536 tokens in steps of 1024; a stored value outside that range or off a step SHALL be clamped to the nearest step in range, and a settings file without the value SHALL yield the default.
A value changed while loading SHALL be written back to the settings file.

#### Scenario: Default note length
- **WHEN** the settings file has no maximum note length
- **THEN** the maximum note length is 10240 tokens

#### Scenario: An out-of-range value is clamped and written back
- **WHEN** the settings file holds a maximum note length below 1024, above 65536, or off a 1024 step
- **THEN** Steno uses the nearest in-range step and writes it back to the file

### Requirement: Maximum note length stepper
Settings > AI Provider SHALL show a "Maximum note length" stepper with the value in tokens (for example "10,240 tokens") only when the configured provider family sends the limit with its request: Anthropic (API key) and Amazon Bedrock (SigV4).
A change made with the stepper SHALL be saved at once and confirmed with the "Saved" mark.

#### Scenario: Stepping the value saves it
- **WHEN** the user steps Maximum note length in Settings
- **THEN** the new value is saved and "Saved" shows beside the section picker

#### Scenario: The row shows only where the limit is sent
- **WHEN** the configured provider is Kiro CLI (local login) or OpenAI-compatible
- **THEN** Settings shows no Maximum note length row

### Requirement: Live model discovery
When Settings > AI Provider opens, or the provider or AWS profile changes, Steno SHALL list the models the provider offers, off the main actor, and offer them in the Model picker alongside the Custom entry.
A list that loaded SHALL be kept for the rest of the app run for that provider and profile; a failed one MUST NOT be kept, so it is tried again.
The Anthropic provider SHALL keep its curated list.

#### Scenario: A profile change reloads the list
- **WHEN** the user changes the AWS profile with Bedrock selected
- **THEN** the picker shows the built-in list until the list for the new profile loads

### Requirement: kiro-cli model listing
For kiro-cli Steno SHALL run `kiro-cli chat --list-models` and read the model id from each model row, skipping every other line.

#### Scenario: kiro-cli lists its models
- **WHEN** kiro-cli is the selected provider and `kiro-cli chat --list-models` prints its model table
- **THEN** the picker lists each model id in the order kiro-cli prints them, and no heading or notice line

### Requirement: Bedrock model listing
For Amazon Bedrock Steno SHALL call `ListInferenceProfiles` (`GET https://bedrock.<region>.amazonaws.com/inference-profiles?typeEquals=SYSTEM_DEFINED&maxResults=1000`, following `nextToken`) signed with SigV4 for the configured AWS profile.
Steno SHALL keep only active Anthropic Claude profiles and offer one entry per model, preferring the `global.` profile, then the `us.` one.

#### Scenario: Bedrock lists Claude profiles
- **WHEN** Amazon Bedrock is the selected provider and `ListInferenceProfiles` returns profiles across pages, for several model providers and geographic prefixes
- **THEN** the picker lists one entry per Claude model, using its `global.` profile where one exists, and no other provider's model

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

### Requirement: OpenRouter provider selection
Selecting OpenRouter SHALL set and persist together the OpenRouter family, the `https://openrouter.ai/api/v1` endpoint, bearer authentication, and the default model `openrouter/free`.
The key reference SHALL point at the stored OpenRouter Keychain key when one is present, and otherwise at the `OPENROUTER_API_KEY` environment variable.
The picker SHALL read back OpenRouter as the selected provider when the settings hold the OpenRouter family.

#### Scenario: Selecting OpenRouter
- **WHEN** the user selects OpenRouter with no stored OpenRouter key
- **THEN** the settings hold the OpenRouter family and endpoint, model `openrouter/free`, and a key reference to `OPENROUTER_API_KEY`, and they survive a reload

#### Scenario: OpenRouter reads back
- **WHEN** the settings hold the OpenRouter family
- **THEN** the picker shows OpenRouter as the selected provider

### Requirement: Keys stored per provider
Each provider that takes an API key SHALL store it in its own Keychain item: Anthropic in account `provider-key` and OpenRouter in account `openrouter-key`, both under service `dev.steno.Steno`.
Saving or removing a key SHALL act only on the active provider's item.

#### Scenario: Keys do not overwrite each other
- **WHEN** the user saves an Anthropic key, selects OpenRouter, and saves an OpenRouter key
- **THEN** both keys stay stored, and selecting Anthropic again points at the Anthropic key

### Requirement: OpenRouter model list and free filter
With OpenRouter selected, the model list SHALL load live from `GET <endpoint>/models` and SHALL fall back to a built-in list headed by `openrouter/free` when the call fails.
A model SHALL count as free when its id ends in `:free` or is `openrouter/free`.
Settings SHALL offer a "Free models only" toggle, persisted in the settings file and off by default, that limits the list to free models.
The configured model SHALL stay listed even when the filter would hide it.

#### Scenario: Free filter on
- **WHEN** the live list holds `openrouter/free`, `meta-llama/llama-4:free`, and `anthropic/claude-sonnet-5` and the filter is on
- **THEN** the picker lists `openrouter/free` and `meta-llama/llama-4:free` only, plus the configured model if it is neither

#### Scenario: Listing fails
- **WHEN** the models call fails
- **THEN** the picker shows the built-in list and the reason
