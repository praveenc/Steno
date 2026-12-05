## Why

The model defaults were stale: Claude Opus 4.6 on both Bedrock and kiro-cli, and the Bedrock id `global.anthropic.claude-opus-4-6` is not an inference profile in us-west-2 (`ListInferenceProfiles` on 2026-12-05 lists only `global.anthropic.claude-opus-4-6-v1`).
The model list was fixed in code, so a new model needed a new build before Settings could offer it.
The owner wants Claude Opus 5.5 as the default and the list read from what each provider offers.

## What Changes

- Defaults move to Claude Opus 5.5: `global.anthropic.claude-opus-5-5` on Bedrock and `claude-opus-5.5` on kiro-cli.
- An untouched earlier default (Sonnet 4.6 or Opus 4.6) moves to Opus 5.5 at load, and the existing write-back persists it; a model the user chose is never changed.
- The built-in lists carry the current models: Opus 5.5, Sonnet 5.5, Opus 5, Sonnet 5, Opus 4.8, Opus 4.7, and Sonnet 4.6.
- Settings > AI Provider lists the models kiro-cli (`kiro-cli chat --list-models`) and Bedrock (`ListInferenceProfiles`, signed with the configured AWS profile) report, cached per provider and profile for the app run.
- Until the live list returns, and whenever it fails, the picker shows the built-in list; a failure adds "Couldn't load models: <reason>" under the picker.
- The selected model always appears in the picker, and the Custom entry stays.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `summarization-settings`: Editable model identifier (provider defaults, migration, the selected model always listed); new live model discovery and built-in fallback requirements.
- `transcript-summarization`: Summarization configuration and defaults names the new Bedrock default.

## Impact

- `Sources/StenoCore/Summarize/ModelCatalog.swift`: built-in lists, the kiro-cli table parser, Bedrock discovery, and the `ModelDiscovery` cache.
- `Sources/StenoCore/Summarize/AWSSigV4.swift`: signs a query string in canonical order.
- `Sources/StenoCore/Summarize/KiroCLIProvider.swift`, `SummarizationSettings.swift`: defaults and the earlier-default sets.
- `Sources/StenoCore/Summarize/SummarizationSettingsModel.swift`, `Sources/StenoCore/Surfaces/SettingsView.swift`: the picker's list, the failure footnote.
- Bedrock discovery needs `bedrock:ListInferenceProfiles` on the profile; without it the built-in list shows with the reason.
