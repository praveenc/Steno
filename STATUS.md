# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

`capture-meetings` (in progress): detect an active meeting in Zoom, WebEx, or Slack,
capture its live transcript text via Accessibility, manage the session lifecycle, and
write one raw transcript file per meeting. Proposal, design, specs, and tasks are
complete and validated (`--strict`).

## Next action

All implementation tasks are done and unit tested (51 tests passing). The three
Accessibility meeting sources (Zoom, WebEx, Slack) are implemented and wired into the
capture engine through a `CompositeMeetingSource` that probes each platform in order.
Their readers are distilled from proven production capture code, so the AX hierarchy
handling is faithful rather than guessed.

Remaining is one checkpoint that needs a live meeting on this machine:

- Task 6.3: the manual end-to-end check. Grant Accessibility to the built `Steno.app`,
  join a Zoom, WebEx, or Slack meeting with live captions on, and confirm one transcript
  file is written and grows.

Known limitation to watch during that check: sources that expose only a floating,
in-place caption element (rather than a finalized panel or table) may double-append text
as the caption grows, because the accumulator diffs by whole lines and does not collapse
a growing prefix. The common panel and table paths return finalized lines and are clean.

## Phase sequence

1. `scaffold-project` (done, archived): app shell, package, tests, conventions.
2. `capture-meetings` (active): Accessibility capture of Zoom, WebEx, and Slack.
3. `process-transcripts`: preprocess and deduplicate transcripts.
4. `summarize-transcripts`: pluggable providers (Bedrock primary, Apple FoundationModels backup, plus OpenAI-compatible, Anthropic Messages, and OpenRouter adapters).
5. `notes-vault`: Obsidian-compatible markdown notes and an index.
6. `onboarding-setup`: first-run wizard for provider config and guided vault detection.
