## 1. Shared path resolver
- [x] 1.1 Add `StenoPaths.baseDirectory` returning `~/.steno`

## 2. Point default resolvers at the base directory
- [x] 2.1 `TranscriptStore.defaultDirectory`
- [x] 2.2 `SummaryStore.defaultDirectory`
- [x] 2.3 `SummarizationSettings.defaultURL`
- [x] 2.4 `CaptureSettings.defaultURL`
- [x] 2.5 `OnboardingState.defaultURL`

## 3. Tests
- [x] 3.1 Base directory is `~/.steno`; every default path resolves under it; leaf names unchanged

## 4. Gates
- [ ] 4.1 swift build, swift test, dash-lint, openspec validate --strict
