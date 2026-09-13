# Steno: session seed

Read this first, then `AGENTS.md`, then `STATUS.md`.
This is a handoff from a long session that ended near its context limit.
It records what shipped, how this repo is worked, the mistakes already made once, and the exact starting point for the next feature.

## What Steno is

A single-process macOS 26 app (pure Swift/SwiftUI, Swift 6.1 strict concurrency) that captures meeting captions from Zoom, Cisco WebEx, and Slack huddles through the macOS Accessibility API, writes transcripts to `~/.steno/transcripts/`, and summarizes them into Obsidian-style Markdown notes in `~/.steno/summaries/` (or a chosen vault) through a configurable AI provider.
Repo: `/Users/pchamart/dev/active/github/docker-github/repos/Steno`.
Local only: there is no git remote. `main` is the mainline in the sense that everything is merged; nothing is pushed anywhere.

## State at handoff

`main` at `43de41d`, tree clean, no active OpenSpec changes, all 7 specs validate, 390 tests in 63 suites pass, build warning-free.
The installed `/Applications/Steno.app` was built from that exact commit and is running.
The user must re-grant Accessibility after every reinstall (ad-hoc signature changes on each rebuild; see below).

### Shipped this session, in order, all archived under `openspec/changes/archive/`

1. `harden-swiftui-layer` (9 commits). Fixed Command+, doing nothing with the main window closed (menu bar item keeps the app alive; the command only set a surface). Moved the Notes list refresh off the main actor (it read every note file and transcript body synchronously). Removed three latent view-state hazards (`@State`-boxed injected model, section tree evaluated three times per render with three `Date()`s, accessibility actions on a non-element). Derived capture state once on `AppModel.captureState`; one shared `CaptureStatusFace` layout. Deleted seven unreferenced symbols. Added `SurfaceRenderingTests` that render every surface and assert drawn pixels, not image size.
2. `harden-webex-capture` (4 commits). Added `"webex meeting"` to `TitleHygiene.junk` (the WebEx fallback title was persisting as a real title, and title was WebEx's only session-split signal). Added `WebexCaptureDiagnostics` (throttled AX-tree dump to `~/.steno/logs/webex-capture-diagnostic.txt` when a meeting window exists but no captions are read). Scoped the lifecycle spec's screen-share and connected-time-reset guarantees to platforms that expose those signals.
3. `webex-call-duration` (3 commits plus the toolchain fix). The first live WebEx dump showed the meeting window carries `role=AXStaticText title="Call duration" value="MM:SS"` at depth 1. `WebexMeetingSource.readCallDuration` now reads it as `connectedElapsed`, reusing `ZoomMeetingSource.parseConnectedElapsed`, so same-titled back-to-back WebEx meetings split on the timer reset like Zoom's do. `Call duration` also counts as an in-meeting signal (the old `Meeting duration` label is not emitted by current WebEx).
4. `build: pin swift to Xcode via a wrapper script` (`43de41d`). See Toolchain below.

Field-confirmed by the user over several days: WebEx capture works once closed captions are turned on inside the meeting.
The WebEx reader runs against the `Cisco-Systems.Spark` process on the user's build.
Not yet field-confirmed: an actual same-titled back-to-back WebEx split.

### Known, deliberately untouched

- The `meeting-capture` spec's `Meeting identity and title` requirement says "stable meeting identifier," but WebEx and Slack always emit `meetingId: ""` and Zoom often does. Repo-wide inconsistency, needs its own change.
- Which of the three WebEx caption layouts (panel, hub `AXCell`, overlay) current WebEx renders. Capture works; the dump predates captions being on, so the layout is unknown.
- Four manual UI checks from `harden-swiftui-layer` (Command+, with window closed, Notes over a real archive, VoiceOver row navigation) were never run; recorded in that archive's `tasks.md`.
- Parked: why `SummarizationSettingsModel.selectedProvider` was written to collapse every non-Kiro family to Bedrock. See the decisions under the next feature; check the archive before undoing it, then move on.
- The AX tree walk on the 1.5s capture tick is main-actor synchronous. Idle CPU is ~5-8% and was that way before this session. Needs an Instruments trace before anyone touches it.

## Toolchain (this bit you the moment you run anything)

The standalone Command Line Tools were updated 2026-09-09 to Swift 6.4 and do not ship `libSwiftUIMacros.dylib`, so a bare `swift build` fails on the first `@State` with "plugin for module SwiftUIMacros not found."
Only Xcode carries that plugin (and the Swift Testing runner).

Always use the wrapper, from any shell:

```bash
Scripts/swift.sh build
Scripts/swift.sh test
Scripts/swift.sh run Steno
```

It pins `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` for one invocation, respects a caller-provided value, and fails early if the path is not an Xcode. `Scripts/bundle.sh` applies the same pin itself.
A repo `mise.toml` `[env]` pin was tried and does not work: the host shell activates mise in `--shims` mode, which does not export `[env]`.

## Non-negotiable process rules

### Git: only inside the container, following the commit doc

Every `git` command runs as `docker exec -w /workspace/repos/Steno my-git-workspace git ...`. Never on the host. The container pins identity and credentials.

Follow `/Users/pchamart/dev/active/tools/liteparse-on-lambda/tmp/git-commits.md` exactly:
- Conventional Commits, imperative, subject 50 chars or fewer, no trailing period, body wrapped at 72.
- Use `git -P` for anything that pages (`log`, `diff`, `show`, `branch`).
- Stage explicit paths, never `git add .`. Review `git -P diff --cached --stat` before committing.
- Never `push`, `reset --hard`, `rebase`, `commit --amend`, `filter-branch`. `reset --soft` and `stash` are fine and were used.
- Never add an agent co-author trailer.
- Split by concern: fix, perf, refactor, test, docs each get their own commit. Every commit must build and pass tests on its own (each was verified this session).
- Write the message to a temp file on the host, copy it into the container with `docker exec -i my-git-workspace bash -c 'cat > /tmp/msg.txt' < /tmp/msg.txt`, commit with `-F`, delete both copies. Heredoc piping straight into `docker exec` produced an empty message.
- Body lines that came out 73 chars and one 51-char subject exist in history; they were left because fixing needs `--amend`. Count lengths before committing, not after.

Merges to `main` are `git merge --ff-only <branch>` after confirming `git merge-base --is-ancestor main <branch>`. Delete the branch after. Linear history, no merge commits.

### Spec-driven workflow: OpenSpec, always

Behavior changes go through `openspec`, never ad-hoc. The repo rule: do not start a new change until the current one is archived.

```bash
openspec new change <kebab-name>
openspec instructions <artifact> --change <name> --json   # proposal, specs, design, tasks; read template + instruction
openspec validate <name> --strict
openspec archive <name> -y        # syncs delta specs into openspec/specs/, moves change to archive/
openspec validate --specs
```

Delta specs use `## ADDED / MODIFIED / REMOVED Requirements`, `### Requirement:` with SHALL/MUST, `#### Scenario:` (exactly four hashes) with `- **WHEN**` / `- **THEN**`. MODIFIED must reproduce the entire requirement block with the header matching exactly. Every requirement needs at least one scenario.

Archive on `main` after merging, then commit the archive as its own `docs(openspec): archive <name>` commit. Once this session the archive was run on the wrong branch; stash, checkout main, pop fixed it, but check `git branch --show-current` first.

### Style

No em dashes or en dashes anywhere: code, comments, commit messages, specs, docs. Use commas, colons, semicolons, parentheses. Before committing, grep every touched file for the two Unicode dash characters (U+2014 and U+2013). Long Markdown puts each sentence on its own line.

### Testing discipline learned the hard way

- A test that asserts only image size passes on a blank render. Inject a fault, confirm the test fails, restore, then trust it. Done for every new test this session.
- `SummarizationCoordinator` defaults `logsDirectory` to the real `~/.steno/logs/`. Every test that constructs one must pass `logsDirectory: { tempDir }` or it appends to the user's real `summarization.jsonl`. Two suites were doing this and were fixed. Verify with a line count of that file before and after `Scripts/swift.sh test`; the delta must be zero.
- `FileManager` is not `Sendable`. Do not capture a stored instance in `Task.detached`; reference `FileManager.default` inside the closure.
- Every model is `@MainActor @Observable`. Views take injected observables as `let` or `@Bindable`, never `@State`.

### Shipping

```bash
Scripts/bundle.sh                       # writes dist/Steno.app, ad-hoc signed as dev.steno.Steno
pkill -f Steno.app; rm -rf /Applications/Steno.app && cp -R dist/Steno.app /Applications/
open /Applications/Steno.app
```

Then confirm: `pgrep -lf Steno.app`, no new file under `~/Library/Logs/DiagnosticReports/Steno*`, and `nm`/`strings` on the installed binary for the new symbols.
The ad-hoc signature changes on every rebuild, so the Accessibility grant drops every time; the user must re-toggle Steno in System Settings. Compare `codesign -dvvv ... | grep ^CDHash=` before and after to confirm.
This terminal has no screen-recording or Apple Events permission, so the UI cannot be driven or captured from here; render tests plus a live launch are the substitute.

### Subagents

One was used for the WebEx investigation. It was slower and costlier ($3.90, 4 min) than reading the files directly, and it fell into a self-polling loop on `subagent_status`, though its final report did correct two scoping errors. Use one for a narrow hard question, not a file sweep.

## Next feature: additional AI providers (start with Anthropic API keys)

User's ask: currently only Kiro CLI is offered (Bedrock too, in fact); add Anthropic, OpenAI, OpenRouter, and generic OpenAI-compatible endpoints. Start with Anthropic.

### Critical finding: most of the backend already exists

Verified at handoff, `Sources/StenoCore/Summarize/`:

- `ProviderFamily` (`SummarizationTypes.swift`) already has four cases: `openAICompatible`, `anthropicMessages`, `bedrockRuntimeSigV4`, `kiroCLI`.
- `AnthropicMessagesProvider.swift` (98 lines) and `OpenAICompatibleProvider.swift` (85 lines) exist and are wired in `SummarizationCoordinator.defaultProviderFactory`, which switches on all four families.
- `KeyReference` already has `.environment(String)`, `.keychain(service:account:)`, `.awsProfile`, `.kiroCLI`. `KeyResolver.swift` resolves them; `KeychainSecretStore` stores keys. `SummarizationSettings` already carries `endpointBaseURL`, `authScheme`, `reasoningEffort`, `model`.
- Tests exist: `SummarizationProviderTests.swift`, `AWSSigV4Tests.swift`, `BedrockRuntimeProviderTests.swift`, `KiroCLIProviderTests.swift`.

The gap is the settings model and UI, not the providers:

- `SummarizationSettingsModel.selectProvider(_:)` (`SummarizationSettingsModel.swift:200`) has a `switch` with `.kiroCLI` and `default` (which maps everything to Bedrock).
- `SummarizationSettingsModel.selectedProvider` (`:221`) returns `.kiroCLI` or `.bedrockRuntimeSigV4` and nothing else; its doc comment says an Anthropic or OpenAI config "reads as Bedrock so the picker always shows a valid selection."
- The picker offers two entries, hardcoded in both `SettingsView.providerForm` and `OnboardingView`'s `SummariesStep` (the shared `providerBinding` and `KeySourceRow` live in `Sources/StenoCore/Surfaces/ProviderSettingsViews.swift`).
- `ModelCatalog.options(for:)` returns a curated Bedrock list or a live kiro-cli list; it has no Anthropic or OpenAI list.
- The key-entry UI (`SecureField` + Save/Remove, `KeySourceRow`) already exists and already writes to Keychain for the non-kiro branch; it is currently gated to the Bedrock path where it is nearly meaningless (Bedrock uses an AWS profile, not a bearer key).

So the Anthropic change is mostly: make `selectProvider` and `selectedProvider` honor `.anthropicMessages`, set that family's defaults (base URL `https://api.anthropic.com`, the `authScheme` Anthropic needs, a default model), add the picker entry in both surfaces, add an Anthropic model list to `ModelCatalog`, make sure the key path resolves `.keychain` for it, and test it. Read `AnthropicMessagesProvider.swift` and `SummarizationSettings.swift` first to see what `authScheme` and `endpointBaseURL` defaults it expects; do not guess the header scheme.

OpenRouter is an OpenAI-compatible endpoint with a different base URL, so it likely fits `openAICompatible` with a preset, not a new family. Decide that in the design.

### Decisions already made (do not re-ask)

1. One OpenSpec change per provider, in this order: Anthropic, OpenAI, OpenRouter, generic OpenAI-compatible. Each is tested thoroughly, merged, archived, bundled, and installed before the next starts. Do not batch them.
2. The user has a real Anthropic API key and will supply it at the machine for end-to-end proof (a real summary written to a note). Unit tests use `FakeTransport` and need no key; the key is only for the final live check, and it goes into Keychain through the app's own Save Key path, never into a file, a log, a test, or a commit.
3. Parked, with a note: `selectedProvider` collapses every non-Kiro family to Bedrock, and its doc comment says this is so "the picker always shows a valid selection," which reads as a deliberate choice. The Anthropic change must still undo the collapse for `.anthropicMessages`, but nobody has yet checked `openspec/changes/archive/` for the change that introduced it or whether a reason (an internal constraint, a half-finished migration) still applies. Do that check as the first step of the Anthropic design, record what you find in that design, and do not spend more than a few minutes on it.

### How to start

1. `openspec new change add-anthropic-provider` (or a name covering the provider set; one change per provider keeps commits small, and the user said start with Anthropic).
2. Read: `SummarizationTypes.swift`, `SummarizationSettings.swift`, `SummarizationSettingsModel.swift` (all of it), `AnthropicMessagesProvider.swift`, `KeyResolver.swift`, `ModelCatalog.swift` (all under `Sources/StenoCore/Summarize/`), `Sources/StenoCore/Surfaces/ProviderSettingsViews.swift`, `SettingsView.providerForm`, `OnboardingView.SummariesStep`, and `openspec/specs/summarization-settings/spec.md` plus `transcript-summarization/spec.md`.
3. Check `SummarizationSettingsModelTests.swift` for how `selectProvider` is tested today and extend the same shape.
4. Branch `add-anthropic-provider`, work through proposal, delta specs, design, tasks; validate strictly; implement; fault-inject the new tests; run `Scripts/swift.sh test` with the log-line-count check; commit by concern; merge ff; archive on main; bundle; reinstall; user re-grants Accessibility.

Keep the two guardrails the codebase already honors: secrets go only to Keychain (never the settings file, never a log), and `KeySourceRow` must describe where the key came from without ever showing it.
