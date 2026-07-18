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

## Package as an app (.app bundle)

The Accessibility permission that capture depends on is granted to an installed
app bundle, not to a bare `swift run` binary. Build a signed bundle with:

```bash
Scripts/bundle.sh            # writes ./dist/Steno.app
```

Install it by copying `dist/Steno.app` to `/Applications`, then grant access once
in System Settings > Privacy & Security > Accessibility. Keep exactly one installed
bundle so the app stays a single, stable entry in that list.

## Signing and Accessibility

`Scripts/bundle.sh` ad-hoc signs the bundle (`codesign --sign -`) with a fixed
bundle identifier (`dev.steno.Steno`). An ad-hoc signature is derived from the
binary contents, so it changes on every rebuild. macOS keys the Accessibility grant
on the signature, which means a rebuilt bundle can lose the grant and need
re-approval. The fixed identifier keeps the app one entry in the Accessibility list
(rather than a new one each build), which is why we always ship a single installed
bundle.

For a grant that survives rebuilds, sign with a stable certificate instead of
ad-hoc: create a self-signed code-signing certificate in Keychain Access and pass
its name to `codesign --sign "<cert name>"`, or use an Apple Developer ID
certificate. Either gives a constant signing identity, so the Accessibility grant
persists across rebuilds.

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
