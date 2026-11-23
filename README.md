# Steno

Steno is a single-process macOS app that captures meeting context and turns
it into clean, Obsidian-compatible notes. It reads live captions from meeting
apps through the macOS Accessibility API, then summarizes each transcript with a
configurable AI provider. It is a slim, pure Swift/SwiftUI rebuild of an earlier
two-part tool (a Swift capture app plus a Node processing service), collapsing
everything into one native application targeting macOS 26+.

Steno watches for meetings on its own and captures Zoom, Cisco WebEx, and Slack
huddles automatically, with no manual start. When a meeting ends it writes the
transcript and, when a summarization provider is configured, an Obsidian-style
Markdown note. Transcripts and notes stay on your Mac.

Capture depends on closed captions being visible in the meeting: Steno reads the
caption text from the Accessibility tree, so captions must be turned on in the
meeting app for anything to be captured.

Status: capture, summarization, the Notes browser, notes/vault storage, and the
first-run setup flow have all shipped. See `openspec/` and `STATUS.md` for the
current state and the change history.

## Requirements

- macOS 26 or later
- Xcode 26 or later. The standalone Command Line Tools are not enough: SwiftUI's
  macros (`@State`, `@Bindable`, and friends) are a compiler plugin that ships only
  inside Xcode, and so is the Swift Testing runner. A bare `swift build` under the
  Command Line Tools fails with "plugin for module SwiftUIMacros not found".

## Build and run

Use the wrapper, which points `swift` at Xcode for one invocation without changing
your machine-wide `xcode-select`:

```bash
# Build the app
Scripts/swift.sh build

# Run it (launches the shell window)
Scripts/swift.sh run Steno
```

The wrapper is just `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift "$@"`
with a check that the path is really an Xcode. If your Xcode lives elsewhere, set
`DEVELOPER_DIR` yourself and the wrapper respects it.

## Test

```bash
Scripts/swift.sh test
```

To see how much main-thread time the capture poll takes in the running app (for example during a meeting), run `Scripts/measure-poll.sh [seconds]`.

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
| `Sources/StenoCore/` | App shell, views, capture, summarization, and notes modules |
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
