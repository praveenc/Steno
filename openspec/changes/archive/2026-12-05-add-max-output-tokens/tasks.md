## 1. Setting

- [x] 1.1 Add `maxOutputTokens` with range, step, default, clamp, and lenient decode to `SummarizationSettings`
- [x] 1.2 Add `SummarizationSettingsModel.maxOutputTokens`, clamped, persisting through `persist()`
- [x] 1.3 Add `ProviderFamily.sendsMaxOutputTokens` and the Maximum note length stepper in Settings > AI Provider > Details

## 2. Providers and status

- [x] 2.1 Pass the setting to both providers from `defaultProviderFactory`; remove the fixed 8192
- [x] 2.2 Read `stop_reason` in both providers and set `MeetingSummary.cutOffAtTokens`
- [x] 2.3 Report `.done(url, cutOffAt:)`, log the cut-off detail, and show the Notes banner

## 3. Tests

- [x] 3.1 `MaxOutputTokensPropertyTests`: clamp and round-trip, stepper save, request body per family, stop reason to status and log
- [x] 3.2 Fault-inject each fix and confirm a test fails, then restore
- [x] 3.3 Review the AI Provider snapshot in light and dark

## 4. Spec

- [x] 4.1 ADDED requirements in `summarization-settings` and `transcript-summarization`
- [x] 4.2 `openspec validate add-max-output-tokens --strict`
