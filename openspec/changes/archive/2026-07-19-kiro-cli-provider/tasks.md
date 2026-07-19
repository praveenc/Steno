## 1. Proposal and spec

- [x] 1.1 Write proposal, design, and the two capability deltas
- [x] 1.2 `openspec validate kiro-cli-provider --strict` reports valid

## 2. Provider family and key reference

- [x] 2.1 Add `ProviderFamily.kiroCLI`
- [x] 2.2 Add `KeyReference.kiroCLI` (non-secret sentinel)
- [x] 2.3 `KeyResolver` resolves `.kiroCLI` to a fixed non-empty sentinel

## 3. Provider implementation

- [x] 3.1 Add `KiroCLIProvider` conforming to `SummarizationProvider`
- [x] 3.2 Build the shared prompt, run kiro-cli non-interactively off the main thread
- [x] 3.3 Strip terminal control sequences, extract and decode the JSON summary
- [x] 3.4 Resolve the binary from PATH with a toolbox fallback
- [x] 3.5 Missing binary reports notConfigured; nonzero exit reports noAccess with a login hint; never include the token
- [x] 3.6 Wire `.kiroCLI` into `SummarizationCoordinator.defaultProviderFactory`
- [x] 3.7 Guard `SummarizationSettings.normalized()` to leave kiro-cli configs untouched

## 4. Settings selection

- [x] 4.1 Add a `selectProvider` action to the settings model (Bedrock or kiro-cli), persisting family, model, endpoint, and key reference
- [x] 4.2 Add a `KeySource.kiroCLI` and surface it in the active key source display
- [x] 4.3 Provider display name reads "Kiro CLI (local login)" for the kiro-cli family
- [x] 4.4 Add a provider Picker to `SettingsView` (Bedrock default, Kiro CLI option); no key needed for kiro-cli
- [x] 4.5 No em or en dashes in any UI string

## 5. Tests

- [x] 5.1 Provider runs kiro-cli and decodes a summary (fake runProcess)
- [x] 5.2 A missing binary reports notConfigured
- [x] 5.3 A nonzero exit reports noAccess and never leaks the prompt or a token
- [x] 5.4 Terminal control sequences are stripped before decoding
- [x] 5.5 `KeyResolver` resolves `.kiroCLI` to a non-empty sentinel
- [x] 5.6 `normalized()` leaves a kiro-cli config unchanged
- [x] 5.7 Settings model `selectProvider` persists the kiro-cli selection and reports the kiro-cli key source and display name

## 6. Validation

- [x] 6.1 `swift build` succeeds with no new package dependency
- [x] 6.2 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` passes, including the new tests
- [x] 6.3 `openspec validate kiro-cli-provider --strict` reports valid
- [x] 6.4 Dash-lint the change and any new source (no em or en dashes)
- [x] 6.5 Rebuild the app bundle via `Scripts/bundle.sh`
