## 1. Meeting summary model and renderer (pure logic first)

- [x] 1.1 Define `MeetingSummary` (title, overview, participants, keyPoints, decisions, actionItems with optional owner, followUps, optional topics) as a `Codable` value in `StenoCore`
- [x] 1.2 Implement a deterministic Markdown renderer that maps `MeetingSummary` to a stable section layout and omits empty optional sections
- [x] 1.3 Unit test the renderer (full summary, empty optional sections omitted, action items with and without owners, deterministic output)

## 2. Transport boundary and provider protocol

- [x] 2.1 Define the `HTTPTransport` protocol (send a `URLRequest`, return `(Data, HTTPURLResponse)`) and a URLSession-backed implementation
- [x] 2.2 Define a fake `HTTPTransport` that returns canned responses for tests
- [x] 2.3 Define the `SummarizationProvider` protocol (`summarize(_ request) async throws -> MeetingSummary`) and the request value (transcript text, title, platform, date, duration)
- [x] 2.4 Define provider errors (not configured, no access, network, decode) surfaced through status

## 3. OpenAI-compatible provider (default: Bedrock Mantle)

- [x] 3.1 Build the OpenAI Responses request (model, input, strict-JSON instruction for the `MeetingSummary` shape, reasoning effort)
- [x] 3.2 Attach the bearer token and target the configured base URL (default Bedrock Mantle in us-west-2)
- [x] 3.3 Decode the response into `MeetingSummary`; treat a decode failure as a provider error
- [x] 3.4 Unit test request building and response decoding against the fake transport (success, non-2xx, malformed JSON)

## 4. Anthropic Messages provider

- [x] 4.1 Build the Anthropic Messages request for the `MeetingSummary` shape (endpoint direct or via Mantle Messages family, bearer token, reasoning effort mapping)
- [x] 4.2 Decode the response into `MeetingSummary`; treat a decode failure as a provider error
- [x] 4.3 Unit test request building and response decoding against the fake transport

## 5. Configuration and key handling

- [x] 5.1 Define the summarization settings model (enabled, provider family, endpoint base URL, model, reasoning effort, key reference, auto-on-end, minimum transcript length, summaries directory) with safe defaults
- [x] 5.2 Default to Bedrock Mantle in us-west-2, model `global.anthropic.claude-sonnet-4-6`, high reasoning effort
- [x] 5.3 Resolve the bearer token from the environment or the macOS Keychain via the key reference; never persist the secret in settings
- [x] 5.4 Unit test defaults, disabled state, and key resolution (present, absent, not-configured)

## 6. Best-effort coordinator and triggers

- [x] 6.1 Implement `SummarizationCoordinator` (read transcript, call provider, render Markdown, write one `.summary.md` to the summaries directory) with all failures caught and recorded as status
- [x] 6.2 Enforce the minimum-content threshold (skip trivially short transcripts) and the single-flight guard (one summarization at a time)
- [x] 6.3 Implement launch-time backfill: summarize saved transcripts that lack a summary file, subject to enablement, configuration, and minimum length
- [x] 6.4 Publish observable status (idle, summarizing, done with file URL, failed with reason, skipped, not-configured)
- [x] 6.5 Unit test the coordinator with the fake provider (success writes one file; failure writes nothing and records status; disabled, not-configured, and too-short skip cleanly; single-flight serializes; backfill picks up missing summaries)

## 7. App wiring and UI

- [x] 7.1 Observe the capture engine's session-end / last-saved signal at the app layer and hand the transcript URL to the coordinator (capture engine gains no summarization dependency)
- [x] 7.2 Add a manual "Summarize" action for a saved transcript that runs the pipeline regardless of the automatic setting
- [x] 7.3 Surface summarization status near the last-saved affordance (summarizing, done with reveal, failed with reason), without per-step notifications

## 8. Validate and verify

- [x] 8.1 `swift build` succeeds with no new package dependency
- [x] 8.2 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` passes, including all new unit tests
- [x] 8.3 `openspec validate summarize-transcripts --strict` reports valid
- [x] 8.4 Dash-lint the change and any new source (no em or en dashes)
- [x] 8.5 Rebuild the app bundle via `Scripts/bundle.sh`

## Deferred (fast-follow, not this change)

- [ ] D.1 AWS SigV4 named-profile authentication behind the same `SummarizationProvider` protocol (introduces the AWS SDK for Swift), for users who authenticate with named AWS profiles instead of a Bedrock API key
- [ ] D.2 Rich provider-configuration UI in onboarding-setup (this change ships defaults and a settings model only)
