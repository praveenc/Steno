## 1. Spec

- [x] 1.1 MODIFIED delta of "Editable AWS profile" with the picker, verification, and default scenarios
- [x] 1.2 `openspec validate add-aws-profile-picker --strict`

## 2. Tests first

- [x] 2.1 `Tests/StenoTests/AWSProfilePropertyTests.swift`: default profile, environment file overrides, seeded discovery over random layouts, CRLF headers
- [x] 2.2 `Tests/StenoTests/AWSProfileVerifierTests.swift`: STS success, auth failure, timeout, missing credentials, latest check wins, not-found option
- [x] 2.3 Confirm the default and environment override tests fail on the unfixed code

## 3. Implementation

- [x] 3.1 `defaultAWSProfile = "default"` in `SummarizationSettings`
- [x] 3.2 Profile discovery and environment file overrides in `AWSCredentialResolver`; `parseINI` splits on any newline
- [x] 3.3 `AWSProfileVerifier` with an injectable transport and credential source
- [x] 3.4 Profile list, options, and verification state in `SummarizationSettingsModel`
- [x] 3.5 Picker and sign-in status row in Settings
- [x] 3.6 Update tests that pinned `001` as the default

## 4. Verification

- [x] 4.1 Fault-inject each fix and confirm a test fails, then restore
- [x] 4.2 Snapshots `settings-provider-profile-verified` and `-failed`, light and dark
- [x] 4.3 Live check against the real AWS files and STS with a throwaway harness, then delete it
- [x] 4.4 Build with no warnings; full test suite passes three times in a row
