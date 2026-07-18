## 1. Swift package and app entry point

- [x] 1.1 Create `Package.swift` with a `StenoCore` library, a `Steno` executable, and a `StenoTests` test target, macOS 26 platform, Swift 6 tools version
- [x] 1.2 Add `Sources/Steno/StenoApp.swift` (thin `@main App` importing StenoCore) and put shell views under `Sources/StenoCore/`
- [x] 1.3 Confirm the app compiles as a single-process target (no background service)

## 2. Navigation shell

- [x] 2.1 Add a `Surface` enum (`record`, `notes`, `settings`) as the single source of truth, each with a display title and system image
- [x] 2.2 Add `ContentView` using `NavigationSplitView` with a sidebar listing the three surfaces, Record selected by default
- [x] 2.3 Add placeholder views (`RecordView`, `NotesView`, `SettingsView`), each rendering a label with its surface name

## 3. Test harness

- [x] 3.1 Add `Tests/StenoTests` using Swift Testing (`import Testing`)
- [x] 3.2 Add a test asserting `Surface.allCases` is exactly Record, Notes, Settings and each title is non-empty

## 4. Tracking files and repository conventions

- [x] 4.1 Add `.gitignore` (Swift/SPM: `.build/`, `.swiftpm/`, `DerivedData/`, `.DS_Store`)
- [x] 4.2 Add `LICENSE` (MIT)
- [x] 4.3 Add `README.md` (product summary, build/test/run, `xcode-select` note, OpenSpec pointer)
- [x] 4.4 Add `AGENTS.md` (orientation, resume steps, container-only git rule)
- [x] 4.5 Add `STATUS.md` (active change, next action, phase sequence)
- [x] 4.6 Add `CHANGELOG.md` (Keep a Changelog format, unreleased scaffold entry)

## 5. Build and validate

- [x] 5.1 Run `swift build` and confirm it compiles
- [x] 5.2 Run `openspec validate scaffold-project --strict` and confirm it passes
- [x] 5.3 Commit inside the container using Conventional Commits
