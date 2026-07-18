# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

`capture-meetings` (in progress): detect an active meeting in Zoom, WebEx, or Slack,
capture its live transcript text via Accessibility, manage the session lifecycle, and
write one raw transcript file per meeting. Proposal, design, specs, and tasks are
complete and validated (`--strict`).

## Next action

Implement the `capture-meetings` tasks, starting with the pure-logic core (session
lifecycle, transcript diffing, filename, title hygiene) and its unit tests, then the
Accessibility integration per platform.

## Phase sequence

1. `scaffold-project` (done, archived): app shell, package, tests, conventions.
2. `capture-meetings` (active): Accessibility capture of Zoom, WebEx, and Slack.
3. `process-transcripts`: preprocess and deduplicate transcripts.
4. `summarize-transcripts`: pluggable providers (Bedrock primary, Apple FoundationModels backup, plus OpenAI-compatible, Anthropic Messages, and OpenRouter adapters).
5. `notes-vault`: Obsidian-compatible markdown notes and an index.
6. `onboarding-setup`: first-run wizard for provider config and guided vault detection.
