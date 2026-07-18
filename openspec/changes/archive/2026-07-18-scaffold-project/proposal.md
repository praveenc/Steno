## Why

Steno is a ground-up, slim rebuild of a working meeting-notes capture tool. Before any capture, transcript, summarization, or notes work can land, the project needs a buildable, single-process SwiftUI macOS app skeleton with its navigation shell and test harness in place, plus the repository conventions (OpenSpec-driven changes, Conventional Commits, container-only git) that every later change will rely on. This change establishes that foundation so subsequent feature changes build on a stable, verifiable base.

## What Changes

- Create a Swift Package (`Package.swift`) with a `StenoCore` library target, a thin executable app target `Steno`, and a `StenoTests` test target, targeting macOS 26+ and the Swift 6 toolchain.
- Add the application entry point (a SwiftUI `@main` `App`) that launches a single main window with no separate background service.
- Add the primary navigation shell presenting three surfaces: Record, Notes, and Settings, each rendering a labeled placeholder pending its own feature change.
- Add a test harness (`swift test`) with an initial test that asserts the shell exposes the three surfaces.
- Add project tracking and license files: `README.md`, `AGENTS.md`, `STATUS.md`, `CHANGELOG.md`, `LICENSE` (MIT), and `.gitignore`.
- Adopt repository conventions: OpenSpec spec-driven workflow, Conventional Commits, and the mandatory container-only git/gh workflow.

## Capabilities

### New Capabilities
- `app-shell`: the ability to launch Steno as a single-process macOS app that presents a main window and lets the user navigate between the Record, Notes, and Settings surfaces.

### Modified Capabilities
<!-- None: this is the first change; there are no existing specs to modify. -->

## Impact

- New repository at `repos/Steno` (git, branch `main`).
- Toolchain: Swift 6.3+, macOS 26+ SDK. No external package dependencies introduced yet.
- Establishes `openspec/` as the source of truth for behavior and the `.kiro`, `.claude`, `.codex`, `.pi` tool integrations created by `openspec init`.
- No capture, transcript processing, summarization, notes/vault, or setup-wizard behavior yet; those are separate, sequenced changes.
