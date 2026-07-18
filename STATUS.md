# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

`capture-meetings` (in progress): detect an active meeting in Zoom, WebEx, or Slack,
capture its live transcript text via Accessibility, manage the session lifecycle, and
write one raw transcript file per meeting. Proposal, design, specs, and tasks are
complete and validated (`--strict`).

## Next action

Everything except the three live-meeting Accessibility sources is implemented and
tested (29 tests passing). Done so far: the pure-logic capture core, the Accessibility
permission layer, the transcript store and writer, the polling capture engine, the
Record surface (needs-permission, idle, and capturing states), and the `.app` bundling
script with signing docs.

Remaining is one checkpoint that needs a live meeting on this machine:

- Tasks 2.2, 2.3, 2.4: the AX-based `MeetingSource` for Zoom, WebEx, and Slack. These
  require reading real caption view hierarchies with Accessibility Inspector, so they
  are tuned together against a running meeting. Until then a `NullMeetingSource` stands
  in and the engine, store, and UI are exercised through a fake source in tests.
- Task 6.3: the manual end-to-end check (grant Accessibility, join a Zoom meeting with
  live captions, confirm one transcript file is written and grows).

## Phase sequence

1. `scaffold-project` (done, archived): app shell, package, tests, conventions.
2. `capture-meetings` (active): Accessibility capture of Zoom, WebEx, and Slack.
3. `process-transcripts`: preprocess and deduplicate transcripts.
4. `summarize-transcripts`: pluggable providers (Bedrock primary, Apple FoundationModels backup, plus OpenAI-compatible, Anthropic Messages, and OpenRouter adapters).
5. `notes-vault`: Obsidian-compatible markdown notes and an index.
6. `onboarding-setup`: first-run wizard for provider config and guided vault detection.
