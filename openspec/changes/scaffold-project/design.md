## Context

Steno replaces a larger two-part system (a Swift capture app plus a Node processing service, with deferred Tauri and Python pieces) with a single, pure Swift/SwiftUI macOS application targeting macOS 26+. This first change delivers only the app skeleton: a buildable package, the app entry point, the three-surface navigation shell, a test harness, and repository conventions. It intentionally contains no capture, transcript, summarization, or notes logic. Those arrive as later, sequenced OpenSpec changes.

## Goals / Non-Goals

**Goals:**
- A `swift build` that compiles a runnable single-process macOS app.
- A navigation shell exposing exactly three surfaces (Record, Notes, Settings), each with a labeled placeholder.
- A `swift test` target with at least one passing test that pins the shell contract.
- Repository conventions in place: OpenSpec workflow, Conventional Commits, container-only git, and the tracking files (README, AGENTS, STATUS, CHANGELOG, LICENSE, .gitignore).

**Non-Goals:**
- Screen/audio capture, Accessibility integration, or platform detection (Zoom, WebEx, Slack).
- Transcript preprocessing, deduplication, or the summarization providers (Bedrock, Apple FoundationModels, and the OpenAI-compatible/Anthropic/OpenRouter adapters).
- Obsidian-compatible note writing, vault indexing, or the first-run setup wizard.
- Producing a signed, distributable `.app` bundle (build-time packaging is a later concern).

## Decisions

**Swift Package Manager with an executable target, not an Xcode project.**
An SPM `executableTarget` keeps the project text-only, diff-friendly, and buildable from the command line (`swift build`, `swift test`) inside the OpenSpec + agent workflow. Rationale over an `.xcodeproj`: no binary project file to merge, and the container/agent loop drives everything from the CLI. Trade-off: a bare `swift build` product is an executable, not a packaged `.app`; bundle packaging (Info.plist, signing, Accessibility entitlement) is deferred to a later change and noted as a risk.

**Split a `StenoCore` library from the thin `Steno` executable.**
All shell logic and views live in a `StenoCore` library target; the `Steno` executable target contains only the SwiftUI `@main` entry point and imports `StenoCore`. Rationale: an executable target carrying `@main` cannot be cleanly unit tested (the entry point conflicts inside the test bundle), and the roadmap's feature modules (capture, transcript, summarize, notes, setup) need a shared library home anyway. Tests depend on `StenoCore` via `@testable import`. Trade-off: one extra target now, repaid immediately by testability and future module structure.

**SwiftUI `@main App` in the executable target.**
The entry point is a SwiftUI `App` with a single `WindowGroup`. This is the idiomatic single-process pattern and removes any need for a separate background service (a core simplification goal). Alternative considered: AppKit `NSApplicationMain` with a manual run loop, rejected as heavier and unnecessary for a SwiftUI-first UI.

**`NavigationSplitView` sidebar for the three surfaces.**
The shell uses a `NavigationSplitView` with a sidebar list of three items (Record, Notes, Settings), driven by a `Surface` enum that is the single source of truth for the surface set. Rationale: it mirrors the sidebar heritage of the prior app and makes the "exactly three surfaces" contract trivially testable by asserting over the enum's `allCases`. Alternative considered: a `TabView`, rejected as less consistent with a future multi-pane Notes browser. Note: Settings may later move to the standard macOS Settings scene (Cmd+comma); for the scaffold it stays a sidebar surface to keep the contract simple.

**Swift Testing (`import Testing`) for the test target.**
The initial test uses the Swift Testing framework bundled with the toolchain rather than XCTest, matching the modern default. The first test asserts `Surface.allCases` contains exactly Record, Notes, and Settings, and that each has a non-empty title. This pins the shell contract that the spec defines.

**OpenSpec spec-driven workflow as the source of truth.**
Behavior lives in `openspec/`. Human-facing tracking is split: `README.md` (product and build/test), `AGENTS.md` (stable agent orientation plus the container-commit rule), `STATUS.md` (thin, volatile: active change, next action, phase sequence), and `CHANGELOG.md` (release history). No `ROADMAP.md`: the change proposals and `openspec list` are the roadmap.

## Risks / Trade-offs

- Running `swift test` on this machine requires the full Xcode toolchain to be selected (`xcode-select`), whereas `swift build` works with the Command Line Tools alone. → Mitigation: verify `swift build` in this change; document the `xcode-select` switch in README and defer running the test suite until the toolchain is confirmed, rather than forcing a `sudo` mid-scaffold.
- A bare SPM executable is not a packaged, signed `.app`, so behaviors that depend on bundle identity or entitlements (notably Accessibility, needed for capture) will not work until a packaging change lands. → Mitigation: scope the scaffold to compile-and-launch only; track bundling as an explicit later change.
- The three-surface set is intentionally rigid to keep the contract testable; adding surfaces later is a spec change, not an ad-hoc edit. → Accepted trade-off.

## Migration Plan

Not applicable: new repository with no existing state, data, or users to migrate.

## Open Questions

- Should Settings become the standard macOS Settings scene (Cmd+comma) rather than a sidebar surface? Deferred to the onboarding/settings change.
- Minimum deployment target: pinned to macOS 26 for now; revisit if broader compatibility becomes a goal.
