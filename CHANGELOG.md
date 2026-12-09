# Changelog

All notable changes to Steno are documented here. The format is based on
Keep a Changelog, and this project aims to follow Semantic Versioning.

## [Unreleased]

## [0.3.0] - 2026-12-08

### Added

- The setup wizard's summaries step offers the model choice: the AWS profile and
  sign-in status for Bedrock, "Free models only" for OpenRouter, the model picker,
  and the Custom model field. Settings and the wizard share one view.

### Changed

- Specs are shortened so `openspec validate --specs --strict` passes. No behavior changes.
- CI skips the build when a change touches only docs, specs, or agent config.

### Fixed

- Stop Recording during a live meeting no longer starts a new transcript on the
  next poll. Steno ignores the stopped meeting until it ends; a different meeting
  records at once.
- Settings explains a stale Screen Recording grant: quit and reopen Steno, or
  remove Steno from the list in System Settings and add it again.

## [0.2.0] - 2026-12-07

### Added

- OpenRouter as a summarization provider: one API key reaches OpenRouter's models
  through Chat Completions. The model list loads live, and a "Free models only"
  toggle limits it to free models (ids ending in `:free`, and `openrouter/free`).
  A fresh OpenRouter setup uses `openrouter/free`, which never bills.
- `Scripts/install-local.sh` builds and installs the current checkout, and
  `Scripts/reset-first-run.sh` backs up and clears the setup flag and settings so
  the setup wizard shows again (`--restore` undoes it).

### Changed

- Each API-key provider keeps its own Keychain item, so an Anthropic key and an
  OpenRouter key no longer replace each other. Existing Anthropic keys keep working.

### Fixed

- The setup wizard's notes step shows the real default folder
  (`~/.steno/summaries`) and marks Steno's folder as chosen, instead of a
  folder name with no path and a greyed-out button.

## [0.1.0] - 2026-12-07

### Added

- Project scaffold: Swift package with a `StenoCore` library and a thin `Steno`
  executable, targeting macOS 26+.
- App shell: a single-process SwiftUI app presenting three surfaces (Record, Notes,
  Settings) via a navigation sidebar, each with a labeled placeholder.
- Test harness (Swift Testing) with a test pinning the three-surface contract.
- Meeting capture core: a `MeetingSource` boundary, a session lifecycle state
  machine (start, continue, switch, end) with a leave-rejoin grace window, incremental
  transcript diffing, filename generation, and title hygiene, all unit tested.
- Accessibility permission layer with a prompt and a deep link to the Accessibility
  settings pane, behind a testable protocol.
- Transcript store and per-session file writer (default location
  `~/Library/Application Support/Steno/transcripts/`).
- Polling capture engine that reads a source, advances the session, and appends
  captured lines, with a testable per-poll step.
- Accessibility meeting sources for Zoom, WebEx, and Slack, plus a
  `CompositeMeetingSource` that probes each platform in order and returns the first
  active meeting. The caption, title, and detection readers are distilled from proven
  production capture code; every path is read-only (no synthesized clicks, menu
  automation, or clipboard access). The pure parsing and classification logic is unit
  tested (57 tests total).
- Record surface with needs-permission, idle (watching), and capturing states,
  including an elapsed timer and a Stop control.
- `Scripts/bundle.sh`: packages `Steno.app` with a fixed bundle identifier
  (`dev.steno.Steno`) and an ad-hoc signature, for the one-time Accessibility grant.
- Caption dedupe in the transcript accumulator, ported from proven production
  capture: exact-duplicate suppression over a bounded rolling window (a still-visible
  line is captured once, but a short repeated utterance can recur after the window
  rolls), progressive-build collapse (a growing line replaces its shorter partial in
  place), and reverse-containment skip. The session file is rewritten from the
  deduplicated state on each change rather than appended, so it always mirrors the
  current transcript.
- Capture lifecycle notifications behind a `CaptureNotifying` protocol: a
  "Recording started" notification when a meeting is detected and a "Transcript saved"
  notification (with title, line count, and file name) when a session ends. Silent by
  default; posts system notifications through `UserNotifications` when Steno runs from
  the app bundle. The Record surface shows a continuous-save hint with a
  "Show in Finder" link while capturing, and a "last saved" chip with a reveal button
  when idle.
- Repository conventions: OpenSpec spec-driven workflow, Conventional Commits, and a
  container-only git workflow.
- Tracking files: README, AGENTS, STATUS, and this changelog; MIT license.
- Release packaging: `Scripts/make-dmg.sh` wraps `Steno.app` in a drag-to-install
  disk image, and a `Release` workflow builds and tests on a `v*` tag, then publishes
  the DMG and its SHA-256 on a GitHub Release. Developer ID signing and notarization
  run only when the Apple secrets are set; until then releases are signed ad-hoc.

### Changed

- Git runs on the host with signed commits; the container-only git workflow is gone.
  `Scripts/bundle.sh` reads the build number from git directly, or from `STENO_BUILD`.
