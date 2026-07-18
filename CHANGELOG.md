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
- Repository conventions: OpenSpec spec-driven workflow, Conventional Commits, and a
  container-only git workflow.
- Tracking files: README, AGENTS, STATUS, and this changelog; MIT license.
