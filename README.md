# Steno

Steno is a single-process macOS app that captures meeting audio context and turns
it into clean, Obsidian-compatible notes. It is a slim, pure Swift/SwiftUI rebuild
of an earlier two-part tool (a Swift capture app plus a Node processing service),
collapsing everything into one native application targeting macOS 26+.

Status: early scaffold. Only the app shell exists today. Capture, transcript
processing, summarization, notes/vault, and the first-run setup wizard land as
separate, sequenced changes (see `openspec/` and `STATUS.md`).

## Requirements

- macOS 26 or later
- Swift 6.1+ toolchain (Xcode 26+ or matching Command Line Tools)

## Build and run

```bash
# Build the app
swift build

# Run it (launches the shell window)
swift run Steno
```

## Test

Tests use the Swift Testing framework, which ships with the full Xcode toolchain
(the Command Line Tools alone build the app but do not include the test runner).
Point the build at Xcode for the test command, without changing your global
toolchain selection:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

## Project layout

| Path | What it holds |
|---|---|
| `Sources/Steno/` | Thin executable: the SwiftUI `@main` entry point |
| `Sources/StenoCore/` | App shell, views, and (later) feature modules |
| `Tests/StenoTests/` | Unit tests for StenoCore |
| `openspec/` | Spec-driven change proposals and specs (source of truth for behavior) |

## Working with specs

Behavior is defined in `openspec/`. To see the roadmap and active work:

```bash
openspec list            # changes in flight
openspec show <change>   # a specific proposal
openspec validate --strict
```

## Contributing

- Follow Conventional Commits (`type(scope): subject`).
- All git and gh operations run inside the git-ops container. Never commit from the
  host. See `AGENTS.md` for the container workflow.
