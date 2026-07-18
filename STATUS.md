# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

`scaffold-project` (in progress): buildable single-process SwiftUI app shell with the
three surfaces (Record, Notes, Settings), a test harness, and repository conventions.

## Next action

`scaffold-project` is built, tested (2 tests passing), and validated (`--strict`).
Next: archive it (`openspec archive scaffold-project`), then begin `capture-meetings`.

## Phase sequence

1. `scaffold-project` (active): app shell, package, tests, conventions.
2. `capture-meetings`: Accessibility capture of Zoom, WebEx, and Slack.
3. `process-transcripts`: preprocess and deduplicate transcripts.
4. `summarize-transcripts`: pluggable providers (Bedrock primary, Apple FoundationModels backup, plus OpenAI-compatible, Anthropic Messages, and OpenRouter adapters).
5. `notes-vault`: Obsidian-compatible markdown notes and an index.
6. `onboarding-setup`: first-run wizard for provider config and guided vault detection.
