## 1. Provider defaults and catalog

- [x] 1.1 Add `defaultBaseURL`, `defaultModel`, and `environmentKeyName` statics to `AnthropicMessagesProvider` (`https://api.anthropic.com/v1`, `claude-sonnet-5`, `ANTHROPIC_API_KEY`)
- [x] 1.2 Add `ModelCatalog.anthropicModels` (default first: `claude-sonnet-5`, `claude-opus-5`, `claude-fable-5-1`, `claude-haiku-4-5-20251001`) and turn `options(for:)` into a switch that returns it for `.anthropicMessages`
- [x] 1.3 Add a `ModelCatalogTests` case asserting the Anthropic list leads with the default and contains no Bedrock inference-profile id; fault-inject by reordering the list, watch it fail, restore

## 2. Settings model

- [x] 2.1 Add a private `defaultKeyReference(for:)` on `SummarizationSettingsModel` returning the remembered AWS profile for Bedrock, `ANTHROPIC_API_KEY` for Anthropic, `.kiroCLI` for kiro-cli, and the app default otherwise
- [x] 2.2 Add an `.anthropicMessages` branch to `selectProvider(_:)` that sets family, endpoint, `authScheme = .anthropicApiKey`, default model, default reasoning effort, and a key reference that is `.keychain` when the `ProviderKeyStore` item holds a value and the environment reference otherwise
- [x] 2.3 Rewrite `selectedProvider` as a switch returning the family for Bedrock, Anthropic, and kiro-cli, and Bedrock for OpenAI-compatible; update the doc comment to say why the fallback exists
- [x] 2.4 Make `removeKey()` revert to `defaultKeyReference(for: settings.providerFamily)`; update `selectProvider`'s doc comment from "two supported backends" to the current set
- [x] 2.5 Add `SummarizationSettingsModelTests`: selecting Anthropic sets every field and persists; Anthropic reads back as `selectedProvider`; selection uses the Keychain reference when a key is stored and the environment reference when not; Remove Key under Anthropic reverts to the environment reference; Remove Key under Bedrock with profile `dev` keeps `dev`; AWS profile survives a Bedrock to Anthropic to Bedrock round trip; a file holding `.openAICompatible` still reads as Bedrock
- [x] 2.6 Fault-inject each new model test (revert the rule it covers, confirm failure, restore)

## 3. Coordinator end to end

- [x] 3.1 Add a `SummarizationCoordinatorTests` case that builds an Anthropic settings value, a `FakeSecrets` with a stored key, a `FakeTransport` returning an Anthropic content envelope around `sampleSummaryJSON`, and the real `SummarizationCoordinator.defaultProviderFactory`; assert the request URL ends in `/v1/messages`, `x-api-key` equals the stored key, `Authorization` is absent, exactly one note is written, and the settings file contains no key value
- [x] 3.2 Fault-inject by pointing the settings at `authScheme = .bearer` and confirm the header assertion fails; restore

## 4. Surfaces

- [x] 4.1 Add Anthropic to both pickers. Done via `ProviderFamily.selectable` plus a shared `ProviderFamily.displayName`, iterated with `ForEach` in `SettingsView.providerForm` and `OnboardingView.SummariesStep`, rather than a third hardcoded line: the deferred extraction in the design became necessary once the render test proved a `Picker` cannot detect a missing tag, so the list had to be a value a test can assert
- [x] 4.2 Add an Anthropic branch to `SettingsView.providerHint` ("Calls the Anthropic Messages API with your API key, stored in the Keychain.")
- [x] 4.3 Update the `providerBinding` doc comment in `ProviderSettingsViews.swift` from "two-option" to describe the selectable set
- [x] 4.4 Add a `SurfaceRenderingTests` case that renders `SettingsView` on the provider category once per selectable provider, using a model whose `settingsURL` is a temp file so `selectProvider` persists nowhere real

## 5. Verify and ship

- [x] 5.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` all green; `~/.steno/logs/summarization.jsonl` line count unchanged before and after
- [x] 5.2 Grep every touched file for U+2014 and U+2013; confirm none
- [x] 5.3 Commit by concern inside the container (feat: model and catalog; fix: removeKey per-family revert if split out; feat: surfaces; test: coverage; docs: openspec), each commit building and passing on its own
- [x] 5.4 Update `STATUS.md` active-change section to describe this change
- [ ] 5.5 `openspec validate add-anthropic-provider --strict`; merge fast-forward to `main`; `openspec archive add-anthropic-provider -y` on `main`; `openspec validate --specs`; commit the archive
- [ ] 5.6 `Scripts/bundle.sh`, reinstall to `/Applications`, launch, confirm no crash report and that `anthropicApiKey` and `claude-sonnet-5` appear in the installed binary's strings
- [ ] 5.7 User re-grants Accessibility, selects Anthropic in Settings, saves the real key through Save Key, and runs a manual summarize on an existing transcript; confirm a note is written and `summarization.jsonl` records `anthropicMessages` with a done outcome
