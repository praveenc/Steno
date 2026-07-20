## 1. Settings model
- [x] 1.1 Add a remembered `awsProfileName` to `SummarizationSettings` (default,
      lenient decode, round-trip) and use it when normalizing to the SigV4 path.
- [x] 1.2 Add profile and model getters and setters to
      `SummarizationSettingsModel`; provider selection keeps Bedrock pointed at
      the remembered profile.

## 2. Settings UI
- [x] 2.1 Add an editable model field (both providers) and an editable AWS
      profile field (Bedrock only) to the Provider section, committed explicitly.

## 3. Tests and gates
- [x] 3.1 Add and update tests for the field round-trip, the setters, profile
      preservation across a provider switch, and normalization.
- [x] 3.2 Run the Swift build and tests, the dash lint, and openspec validate.
