## 1. Reproduce

- [x] 1.1 Confirm only the OpenAI-compatible provider reads `reasoningEffort` (factory, request builders for Bedrock, Anthropic, kiro-cli)
- [x] 1.2 `ReasoningRowTests`: seeded property over every `ProviderFamily`, row shown exactly when the real request carries the effort; fails on current behavior (60 issues)

## 2. Fix

- [x] 2.1 Add `ProviderFamily.sendsReasoningEffort`
- [x] 2.2 Gate the Details Reasoning row on the configured family's predicate
- [x] 2.3 Fault-inject (every family true) and confirm the test fails

## 3. Verify

- [x] 3.1 Regenerate the Settings snapshots and check the AI Provider Details section
- [x] 3.2 Build with no warnings; full test suite passes three times in a row
