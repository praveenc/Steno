# Steno: Agent Instructions

Orientation and rules for any agent (Codex, Kiro, Claude, Pi, or a human) working in
this repository. Read this first, then `STATUS.md` for the current active change.

## What this is

Steno is a single-process macOS app (pure Swift/SwiftUI, macOS 26+) that captures
meeting context and produces Obsidian-compatible notes. It is a slim rebuild of an
earlier Swift-capture-app plus Node-service system; the Node service, Tauri, Python,
and MCP layers are all removed. There is exactly one process and one app.

## Layout

| Path | Purpose |
|---|---|
| `Sources/Steno/` | Thin executable target: the `@main` SwiftUI `App` only |
| `Sources/StenoCore/` | Library target: shell, views, and feature modules (capture, summarization, onboarding). All logic lives here so it is testable without the entry point |
| `Tests/StenoTests/` | Swift Testing unit tests against StenoCore |
| `openspec/` | Source of truth for behavior: change proposals, specs, tasks |

## How to resume

1. Read `STATUS.md` for the active change and the next action.
2. Run `openspec list` and `openspec status --change <name>` to see artifact and task state.
3. Continue the active change's `tasks.md`; do not start a new change until the current one is archived.

## Build and test (run on the HOST, not the container)

The container has no Swift toolchain. Build and test on the host, through the
wrapper that pins `swift` to Xcode:

```bash
Scripts/swift.sh build
Scripts/swift.sh test
```

Do not run a bare `swift build`. The standalone Command Line Tools lack the SwiftUI
macro plugin (`libSwiftUIMacros.dylib`) and the Swift Testing runner, so a bare
`swift build` fails on the first view with "plugin for module SwiftUIMacros not
found". The wrapper sets `DEVELOPER_DIR` to `/Applications/Xcode.app/Contents/Developer`
for one invocation and respects a caller-provided value. `Scripts/bundle.sh` builds
through the same wrapper.

The `openspec` CLI also runs on the host.

## Spec-driven workflow

Behavior changes go through OpenSpec, not ad-hoc edits:

1. Propose a change (`openspec new change <kebab-name>`), author `proposal.md`, `design.md`, `specs/<capability>/spec.md`, and `tasks.md`.
2. Validate strictly: `openspec validate <change> --strict`.
3. Implement the tasks, checking them off as you go.
4. Archive when shipped: `openspec archive <change>`.

Specs use delta headers (`## ADDED/MODIFIED/REMOVED Requirements`), `### Requirement:`
with SHALL/MUST, and `#### Scenario:` with `- **WHEN**` / `- **THEN**`.

## Critical rule: commit only inside the container

All `git` and `gh` operations MUST run inside the git-ops container (`my-git-workspace`),
never on the host. The container pins the correct identity and credentials.

- From the host, drive git through the container, for example:
  `docker exec -w /workspace/repos/Steno my-git-workspace git status`
- Follow Conventional Commits: `type(scope): subject` (imperative, no trailing period,
  subject under ~50 chars, body wrapped at 72).
- Never use `git add -f`. Never add an agent co-author trailer.
- Run a sensitive-file check before every commit (no secrets, credentials, `.env`, tokens).

## Accessibility and the app bundle

Capture reads meeting text through the macOS Accessibility API, which grants
permission to an installed app bundle, not a bare `swift run` binary. Package a
signed bundle with `Scripts/bundle.sh` (writes `dist/Steno.app`), copy it to
`/Applications`, and grant Accessibility and Screen Recording once in System
Settings > Privacy & Security. Keep exactly one installed bundle.

The script signs with the "Steno Local Signing" identity in the login keychain
(created once by `Scripts/make-signing-identity.sh`), so the Accessibility and
Screen Recording grants survive rebuilds. Without that identity it signs ad-hoc
and prints a warning; ad-hoc signatures change on every rebuild and drop both
grants (see README, "Signing and Accessibility").

## Style

No em dashes or en dashes in any docs, comments, commit messages, or specs. Use commas,
colons, semicolons, or parentheses instead.
