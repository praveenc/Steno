## Why

`SummarizationSettingsModel.providerDisplayName` derives a friendly provider name from the endpoint host, and the `summarization-settings` spec requires Settings to show it.
No view reads it.
Since the provider picker landed, Settings names the active provider through the picker's own label, `ProviderFamily.displayName` (for example "Amazon Bedrock (SigV4)"), so the spec describes a display that does not exist and four test asserts guard dead code.

## What Changes

- Remove `SummarizationSettingsModel.providerDisplayName`.
- Remove the two tests that exist only for it, and drop its assert from the two tests that check other behavior.
- Rewrite the "Active provider display name" requirement so it describes what Settings does: the provider picker names the active provider with its family's display name.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `summarization-settings`: "Active provider display name" now requires the picker's family name instead of a name derived from the endpoint host.

## Impact

- `Sources/StenoCore/Summarize/SummarizationSettingsModel.swift`: one computed property removed.
- `Tests/StenoTests/SummarizationSettingsModelTests.swift` and `Tests/StenoTests/KiroCLIProviderTests.swift`: two tests removed, two asserts removed.
- No user-visible change: nothing on screen read the removed property.
