# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

`capture-meetings` (in progress): detect an active meeting in Zoom, WebEx, or Slack,
capture its live transcript text via Accessibility, manage the session lifecycle, and
write one raw transcript file per meeting. Proposal, design, specs, and tasks are
complete and validated (`--strict`).

## Next action

All implementation tasks are done and unit tested (57 tests passing). The three
Accessibility meeting sources (Zoom, WebEx, Slack) are implemented and wired into the
capture engine through a `CompositeMeetingSource` that probes each platform in order.
Their readers are distilled from proven production capture code, so the AX hierarchy
handling is faithful rather than guessed.

Captions now flow through the engine as structured `(speaker, text)` lines and the
accumulator ports the proven caption dedupe: exact-duplicate suppression over a bounded
rolling window, progressive-build collapse (a growing line replaces its shorter partial
in place), and reverse-containment skip. The transcript file is rewritten from the
deduplicated state on each change, so a still-visible or in-place caption is captured
once rather than double-appended. This closes the earlier floating-caption limitation.

Capture lifecycle notifications are in: a "Recording started" notification when a
meeting is detected and a "Transcript saved" notification when a session ends, behind a
`CaptureNotifying` protocol (silent by default, system notifications when bundled). The
Record surface shows a continuous-save hint with a "Show in Finder" link while
capturing, and a "last saved" chip with a reveal button when idle.

Remaining is one checkpoint that needs a live meeting on this machine:

- Task 6.3: the manual end-to-end check. Grant Accessibility to the built `Steno.app`,
  join a Zoom, WebEx, or Slack meeting with live captions on, and confirm one transcript
  file is written, grows, and contains no duplicated caption lines.

## Phase sequence

1. `scaffold-project` (done, archived): app shell, package, tests, conventions.
2. `capture-meetings` (active): Accessibility capture of Zoom, WebEx, and Slack.
3. `process-transcripts`: preprocess and deduplicate transcripts.
4. `summarize-transcripts`: pluggable providers (Bedrock primary, Apple FoundationModels backup, plus OpenAI-compatible, Anthropic Messages, and OpenRouter adapters).
5. `notes-vault`: Obsidian-compatible markdown notes and an index.
6. `onboarding-setup`: first-run wizard for provider config and guided vault detection.
