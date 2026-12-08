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

Install it by copying `dist/Steno.app` to `/Applications`, then grant Accessibility
and Screen Recording once in System Settings > Privacy & Security. Keep exactly one
installed bundle so the app stays a single, stable entry in each list.

## Signing and Accessibility

macOS keys the Accessibility and Screen Recording grants on the app's designated requirement.
An ad-hoc signature's requirement is the binary's own hash, so every rebuild would need both grants again.
A certificate's requirement is "identifier `dev.steno.Steno`, signed by this certificate", which every rebuild still meets.

Create the signing identity once per Mac:

```bash
Scripts/make-signing-identity.sh
```

It makes a self-signed code-signing certificate, "Steno Local Signing", in the login keychain, with its private key usable by `codesign` only.
`Scripts/bundle.sh` signs with it when it is there and falls back to ad-hoc otherwise; set `STENO_SIGNING_IDENTITY` to sign with another identity, such as an Apple Developer ID.
After the first signed install, grant Accessibility and Screen Recording once; later rebuilds keep both.
Switching from an ad-hoc build to a signed one is itself a new requirement, so that first grant is needed even if the ad-hoc build had one.

The certificate is trusted by nothing but this setup: Gatekeeper rejects the app, which does not matter for a bundle built and run on the same Mac.
The fixed bundle identifier keeps the app one entry in each privacy list, which is why there is only ever one installed bundle.

## Testing a branch locally

```bash
Scripts/make-signing-identity.sh   # once per Mac, so rebuilds keep Accessibility and Screen Recording
Scripts/install-local.sh           # build this checkout, replace /Applications/Steno.app, open it
Scripts/reset-first-run.sh         # back up and clear the setup flag and settings, to see the wizard
Scripts/reset-first-run.sh --restore
```

Steno keeps its state in `~/.steno`, outside the app, so reinstalling does not bring the setup wizard back; `reset-first-run.sh` does.
It never touches transcripts or notes.
`--keys` also deletes the stored provider keys, and `--permissions` also resets the Accessibility and Screen Recording grants; use those only to test those steps.
Settings > Advanced > Run Setup Again reopens the wizard without clearing anything.

## Releasing a DMG

`Scripts/make-dmg.sh` wraps `dist/Steno.app` in `dist/Steno-<VERSION>.dmg` (the app plus an `/Applications` link to drag it onto).
The `Release` workflow does this on GitHub: bump `VERSION`, add a `CHANGELOG.md` entry, commit, then push a matching tag.

```bash
git tag v0.1.0
git push origin v0.1.0
```

The workflow runs the tests, builds the app and the DMG, and publishes both the DMG and its SHA-256 on a GitHub Release.
GitHub-hosted runners, macOS included, are free for public repositories.

Without Apple signing secrets, the release is signed ad-hoc.
macOS then blocks the first launch; users open it once through System Settings > Privacy & Security > "Open Anyway", and every update needs Accessibility and Screen Recording granted again.
For a release that opens without a warning and keeps the grants across updates, join the Apple Developer Program and add these repository secrets; the workflow then signs with the Developer ID, notarizes, and staples:

| Secret | Value |
|---|---|
| `DEVELOPER_ID_P12` | `base64 -i cert.p12` of the exported "Developer ID Application" certificate and key |
| `DEVELOPER_ID_P12_PASSWORD` | The password set when exporting the `.p12` |
| `NOTARY_KEY_P8` | `base64 -i AuthKey_XXXX.p8` of an App Store Connect API key (Developer role) |
| `NOTARY_KEY_ID` | That key's ID |
| `NOTARY_ISSUER_ID` | The issuer ID shown on the App Store Connect API keys page |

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
- Sign every commit.
