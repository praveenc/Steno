# Changelog

All notable changes to Steno are documented here. The format is based on
Keep a Changelog, and this project aims to follow Semantic Versioning.

## [Unreleased]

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
  tested (51 tests total).
- Record surface with needs-permission, idle (watching), and capturing states,
  including an elapsed timer and a Stop control.
- `Scripts/bundle.sh`: packages `Steno.app` with a fixed bundle identifier
  (`dev.steno.Steno`) and an ad-hoc signature, for the one-time Accessibility grant.
- Repository conventions: OpenSpec spec-driven workflow, Conventional Commits, and a
  container-only git workflow.
- Tracking files: README, AGENTS, STATUS, and this changelog; MIT license.
