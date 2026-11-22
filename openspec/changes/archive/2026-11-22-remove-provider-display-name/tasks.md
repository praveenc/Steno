## 1. Spec

- [x] 1.1 Rewrite "Active provider display name" in the `summarization-settings` delta to name the picker's family label
- [x] 1.2 `openspec validate remove-provider-display-name --strict`

## 2. Code and tests

- [x] 2.1 Grep `Sources` and `Tests` for `providerDisplayName`
- [x] 2.2 Delete `providerNameBedrock` and `providerNameFromEndpoint`, and drop the `providerDisplayName` assert from `anthropicIsSelectedProvider` and the kiro-cli selection test
- [x] 2.3 Delete `SummarizationSettingsModel.providerDisplayName`
- [x] 2.4 Confirm `selectableProviders` still asserts each family's display name

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build -Xswiftc -warnings-as-errors` and `Scripts/swift.sh test` pass
- [x] 3.2 `rg -w providerDisplayName Sources Tests` prints nothing
- [x] 3.3 No em dash or en dash in any touched file
- [x] 3.4 Archive the change and commit
