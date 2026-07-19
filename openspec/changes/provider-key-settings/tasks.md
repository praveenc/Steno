## 1. Proposal and spec

- [x] 1.1 Write proposal, design, and the summarization-settings spec delta
- [x] 1.2 `openspec validate provider-key-settings --strict` reports valid

## 2. Keychain secret store write and delete

- [x] 2.1 Add `set(_:service:account:)` and `remove(service:account:)` to the `SecretStore` protocol
- [x] 2.2 Implement both in `KeychainSecretStore` (SecItemAdd, SecItemUpdate on duplicate, SecItemDelete), throwing on failure
- [x] 2.3 Keep the read path and `KeyResolver` unchanged

## 3. Settings model

- [x] 3.1 Add a `@MainActor @Observable` settings model that loads and saves `SummarizationSettings`
- [x] 3.2 Expose enable and automatic-on-end as persisted bindings
- [x] 3.3 Add saveKey: write to the Keychain and set `keyReference` to that item, then persist
- [x] 3.4 Add removeKey: delete the Keychain item and revert `keyReference` to the default environment reference, then persist
- [x] 3.5 Expose a derived key-source description (Keychain, environment name, or none) that never reveals the secret

## 4. Settings surface

- [x] 4.1 Replace the `SettingsView` placeholder with a Form bound to the model
- [x] 4.2 Provider key: a SecureField plus Save and Remove actions, with the active key source shown
- [x] 4.3 Enable-summaries and automatic-on-end toggles
- [x] 4.4 Read-only display of provider family, endpoint, model, and reasoning effort
- [x] 4.5 No em or en dashes in any UI string

## 5. Tests

- [x] 5.1 Fake in-memory secret store supporting read, write, and delete
- [x] 5.2 saveKey stores the value and sets a Keychain key reference, persisted to a temp file
- [x] 5.3 removeKey deletes the value and reverts to the environment reference, persisted
- [x] 5.4 Key-source description reflects Keychain, environment, and none
- [x] 5.5 Toggling enable and automatic-on-end persists across a reload

## 6. Validation

- [x] 6.1 `swift build` succeeds with no new package dependency
- [x] 6.2 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` passes, including the new tests
- [x] 6.3 `openspec validate provider-key-settings --strict` reports valid
- [x] 6.4 Dash-lint the change and any new source (no em or en dashes)
- [x] 6.5 Rebuild the app bundle via `Scripts/bundle.sh`
