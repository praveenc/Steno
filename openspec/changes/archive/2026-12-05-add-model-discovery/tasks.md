## 1. Reproduce

- [x] 1.1 `ModelDiscoveryPropertyTests`: the Opus 5.5 defaults and 500 seeded old-default and chosen models; fails on current code (defaults are Opus 4.6, and Opus 4.6 is not migrated)
- [x] 1.2 `aws bedrock list-inference-profiles` in us-west-2 on 2026-12-05: `global.anthropic.claude-opus-4-6` is not a profile; `global.anthropic.claude-opus-5-5` is

## 2. Defaults and built-in lists

- [x] 2.1 Defaults to `global.anthropic.claude-opus-5-5` and `claude-opus-5.5`; the earlier-default sets add Opus 4.6
- [x] 2.2 Built-in Bedrock and kiro-cli lists with Opus 5.5 first, then Sonnet 5.5, Opus 5, Sonnet 5, Opus 4.8, Opus 4.7, Sonnet 4.6

## 3. Discovery

- [x] 3.1 kiro-cli table parser through the existing `SubprocessRunner` runner; property test with random spacing, marks, escapes, and noise lines
- [x] 3.2 `AWSSigV4` signs the query string; AWS `get-vanilla-query-order-key-case` vector
- [x] 3.3 Bedrock `ListInferenceProfiles` with paging, Claude-only filter, `global.` then `us.`; property test with random pages, prefixes, and providers
- [x] 3.4 `ModelDiscovery` cache per provider, profile, and region; failures are not cached
- [x] 3.5 Settings picker: built-in list until the live list loads, the failure footnote, the selected model always listed
- [x] 3.6 Fault-inject each of 2.1 and 3.1 to 3.5 and confirm a test fails

## 4. Verify

- [x] 4.1 `Scripts/swift.sh build --build-tests` warning-free; `Scripts/swift.sh test` green three times
- [x] 4.2 AI Provider snapshots in light and dark, including the failure footnote
- [x] 4.3 Live run: kiro-cli and Bedrock profile `001` both list Opus 5.5
- [x] 4.4 No U+2014 or U+2013 in any touched file
