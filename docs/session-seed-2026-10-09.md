# Steno: session seed (2026-10-09)

Read this first, then `AGENTS.md`, then `STATUS.md`.
It supersedes `docs/session-seed-2026-09-13.md`, which is kept for its history and is otherwise stale.

## State at handoff

`main` holds everything, tree clean, no active OpenSpec changes, 7 specs valid, 427 tests in 65 suites passing, build warning-free.
The installed `/Applications/Steno.app` (CDHash `af5a9559...`) was built from `d0e84a8`; it was not running at handoff.
No git remote; nothing is pushed anywhere.

## Shipped since the last seed (all archived under `openspec/changes/archive/`)

1. `2026-09-14-add-anthropic-provider`: Anthropic (API key) is a third picker entry. Entries come from `ProviderFamily.selectable` plus `ProviderFamily.displayName`. Selecting it sets family, `https://api.anthropic.com/v1`, `.anthropicApiKey`, `claude-sonnet-5`, and a key reference (Keychain if stored, else `ANTHROPIC_API_KEY`). `removeKey()` reverts per family.
2. `2026-09-14-harden-audit-findings`: the static audit report and `disposition.md` (every finding: fixed, deferred with reason, or rejected) archive with it. Fixed: secrets out of the Bedrock profile and the log, helper stderr redacted, a damaged settings file fails closed, platform-change split, per-platform process hold (`isCaptureProcessRunning(for:)`), finalize on stop and on quit (`willTerminateNotification`), saved-transcript hand-off wired in `AppModel.start()` via `engine.onTranscriptSaved`, `>=` timer threshold, process grace floor, 3600 s transport timeout, note paths probed until free, atomic writes, honest Keychain removal (`lastKeyError`, `KeyErrorRow`).
3. `2026-10-03-fix-webex-session-splits`: `Webex multitasking floating window` and `Webex` are generic in `TitleHygiene`; a fallback-titled session adopts the first real title (`CaptureSession.title` is now `var`); `findMeetingWindow` prefers the subject window; the overlay info-row denylist matches exactly without colons; the WebEx diagnostic walks `AXWindows` then `AXChildren` to depth 40, marks `<- chosen`, prints `enabled=false`, and fires when no structured caption layout exists.

## Field evidence from the 2026-10-09 WebEx meeting (on disk, read it first)

- The split fix works: one transcript, `~/.steno/transcripts/WebEx_unknown_2026-10-09_13-01-37.txt`, covered the whole call. Before the fix the 10-02 call became four files.
- Speech is still not captured. The file holds two chat lines (`Ruchi Agrawal: pulled into another call`, `Peter M. O'Donnell (AWS): gtg ttys`), read by the overlay reader from the chat panel, not captions.
- `~/.steno/logs/webex-capture-diagnostic.txt` (written 13:31:58, 43 KB) lists four windows for `Cisco-Systems.Spark`. Window 1 has role `""`, title `Window`, and only two children: `AXButton desc="Close"` and `AXButton desc="More options for closed captions"`. That is the captions panel the user sees at the bottom of the meeting, and its caption text is NOT in its AX children. Window 3 is the chosen meeting window `AWS: FS - Bedrock sync ` (trailing space is real) with the full toolbar including `Closed captions more options`, and a chat `AXTextArea`.
- WebEx version: the running client is 46.9.0.35800, staged under `~/Library/Application Support/Cisco Spark/Webexteams_upgrades_arm/46.9.0.35800_*/Webex.app`. `/Applications/Webex.app` is a 46.8 launcher stub with the same bundle id `Cisco-Systems.Spark`. Never read the version from `/Applications`.
- Captions are turned on from Meetings & Calls > Meeting & Call Controls > Start or stop closed captions (disabled outside a call).

## Next work, in priority order

1. **WebEx 46.9 caption reader.** The panel window exposes no caption text through `AXChildren`. Next change: extend the diagnostic, for any window whose role is empty or `AXUnknown` or that holds a closed-caption button, to dump `AXUIElementCopyAttributeNames` and every string or array attribute value (try `AXValue`, `AXDescription`, `AXChildrenInNavigationOrder`, `AXVisibleChildren`, `AXContents`, `AXSelectedText`, `AXTitleUIElement`), plus a depth-limited walk of any element-array attribute that is not `AXChildren`. Ship it, have the user attend one WebEx with captions on, then write the reader from that dump. If no attribute carries the text, say so plainly: WebEx 46.9 may not expose captions to Accessibility at all, and the fallback is WebEx's own transcript export, which is a product decision for the user. Do not write a reader for an unseen layout.
2. **Chat lines leak into WebEx transcripts.** The overlay reader matches chat-panel text. Once the caption location is known, scope or drop the overlay reader so chat is excluded. Fixture: the two 10-09 lines above.
3. **SwiftUI expert review via sub-agent: requested, not done.** A fan-out of three `pi -p` workers ran 40 minutes, hit the tool timeout, and left no output at all (`/tmp/stenoreview` empty). The vault note `/Users/pchamart/Praveen/pchamart-aws/02.Context/Dev-Tools/pi-headless-subagents.md` records the likely cause: workers launched without `--trust-all-tools` hang silently with empty logs. Retry recipe below.
4. **Anthropic live check never happened.** `summarization.jsonl` has zero `anthropicMessages` entries; the user is on kiro-cli. When they want it: Settings > AI Provider > Anthropic, Save Key, manual summarize, confirm a `done` entry under `anthropicMessages`.
5. **Remaining provider changes,** one OpenSpec change each, in order: OpenAI, OpenRouter, generic OpenAI-compatible. The OpenAI change must decide per-provider Keychain accounts (today one `ProviderKeyStore` item is shared by every bearer provider). OpenRouter is probably an `openAICompatible` preset, not a new family.
6. **Deferred audit findings:** see `openspec/changes/archive/2026-09-14-harden-audit-findings/disposition.md`. Notable: D-07 transcript filename collision, D-14 incomplete responses saved as summaries, D-19 migration version marker, G-01 AX walk off the main actor (needs an Instruments trace first), G-07 accessibility gaps.

### SwiftUI review retry recipe

Files (2,056 lines total): `Sources/Steno/StenoApp.swift`, `Sources/StenoCore/RootView.swift`, and `Sources/StenoCore/Surfaces/*.swift` (MenuBarView, CaptureStatusPill, BrandMark, BrandColor, NotesView, SummarizationStatusView, SettingsView, OnboardingView, ProviderSettingsViews), plus `Summarize/NotesBrowserModel.swift` and `Summarize/SummarizationSettingsModel.swift`.
Worker instructions: read `/Users/pchamart/.pi/agent/skills/swiftui-expert-skill/SKILL.md` fully, its Correctness Checklist, and the references `latest-apis.md`, `state-management.md`, `view-structure.md`, `performance-patterns.md`, `accessibility-patterns.md`, `macos-*.md`; read every assigned file; edit nothing; report findings with file:line and the quoted line, classed BUG, DEPRECATED, SOFT, PERF, A11Y, each with the minimal fix.
Deliberate choices that are not findings: no `Text(timerInterval:)` (it renders `0:05`, the app renders `00:05`); no injectable `FileManager` in `NotesBrowserModel` (not `Sendable`); injected observables are `let` or `@Bindable`, never `@State`; no Liquid Glass unless asked.
Launch with `pi -p --no-session --trust-all-tools --tools read,write --thinking medium`, two or three files per worker, under `nohup ... &` in one call, then poll the result files in later calls with short timeouts rather than blocking one call on `wait`. macOS has no `timeout`; use `gtimeout` if installed. Verify every reported finding against the source before fixing anything, and fix through an OpenSpec change.

## Process rules (unchanged unless marked new)

- Build and test only through `Scripts/swift.sh build` and `Scripts/swift.sh test` (pins Xcode; bare CLT lacks the SwiftUI macro plugin). `Scripts/bundle.sh` pins it itself.
- All git runs in the container: `docker exec -w /workspace/repos/Steno my-git-workspace git ...`. New: if the container is missing, start OrbStack, then `cd /Users/pchamart/dev/active/github/docker-github && docker compose up -d`, then check `git config user.name` before committing.
- Follow `/Users/pchamart/dev/active/tools/liteparse-on-lambda/tmp/git-commits.md`: Conventional Commits, subject 50 chars or fewer, body 72, `git -P`, explicit paths, no push, amend, rebase, or `reset --hard`; `reset --soft` and `stash` are allowed. Gate lengths before committing with this helper (message file written by a quoted heredoc):

```bash
G="docker exec -w /workspace/repos/Steno my-git-workspace git"
commit_checked() { local f=$1; if awk 'NR==1 && length($0)>50{exit 1} NR>1 && length($0)>72{exit 1}' "$f"; then docker exec -i my-git-workspace bash -c "cat > $f" < "$f" && $G commit -F "$f" | tail -1; docker exec my-git-workspace rm -f "$f"; else echo REFUSED; fi; rm -f "$f"; }
```

- OpenSpec for every behavior change: propose, validate `--strict`, implement, merge `--ff-only`, archive on `main`, commit the archive separately. Check `git branch --show-current` before archiving.
- No em or en dashes anywhere; one sentence per line in long Markdown.
- Testing: reproduce the bug in a test first and watch it fail; fault-inject every new test; pass `logsDirectory:` and a temp `notesDirectory:` to any `SummarizationCoordinator` in tests; check the `~/.steno/logs/summarization.jsonl` line count is unchanged across `Scripts/swift.sh test`; run the full suite three times before calling it green.
- New: tests that wait on the main actor use the 15 s `waitUntil` deadline in `CaptureContextTests` (a 2 s deadline flaked under the parallel suite). Never post `willTerminateNotification` in a test; call `AppModel.finalizeForTermination()`.
- New: Swift string literals of 15 bytes or fewer are stored inline and do not appear in `strings(1)`; prove them with `Scripts/swift.sh test -c release --filter ...` instead.
- New: the file read and write tools were unavailable late in this session; quoted heredocs (`cat > f <<'EOF'`) and small Python edits with `assert old in s` were used instead.
- Shipping: `Scripts/bundle.sh`, quit Steno, `rm -rf /Applications/Steno.app && cp -R dist/Steno.app /Applications/`, launch, check no `~/Library/Logs/DiagnosticReports/Steno*`. The ad-hoc signature changes every build, so the user must re-grant Accessibility each time.
- This terminal has no Accessibility permission (`AXIsProcessTrusted` false), so live AX trees come only from Steno's own diagnostic files.
