## Why

Every kiro-cli summary has failed since 2026-10-12 09:30 with `kiro-cli exited 4`.
kiro-cli updated to 2.29.1 that morning, and the user's `chat.agentEngine` is `v3` (Kiro CLI 3.0); `v2` is being deprecated.
Under v3, a non-interactive `kiro-cli chat` with no `--agent` fails to resolve the default agent (`agent "default" not found`) and exits 4, from a terminal as well as from Steno.
The same run with a named agent succeeds.

## What Changes

- The kiro-cli provider runs with `--agent steno-summarizer`, a workspace agent Steno writes into its own kiro-cli working directory (`~/.steno/.kiro-cwd/.kiro/agents/steno-summarizer.json`).
- The agent has no tools, nothing auto-approved, no permission rules, and no MCP servers, matching the existing `--trust-tools=` intent; it is rewritten only when its content differs, so kiro-cli does not reformat it and leave backups.
- An opt-in live test (`STENO_LIVE_KIRO_TRANSCRIPT`) runs the provider against the installed kiro-cli; it is skipped by default.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `transcript-summarization`: the local kiro-cli provider names its own tool-less agent instead of relying on kiro-cli's default agent.

## Impact

- `Sources/StenoCore/Summarize/KiroCLIProvider.swift`: `--agent`, the agent definition, and writing it in `workingDirectory`.
- `Tests/StenoTests/KiroCLIProviderTests.swift`: argument and agent-file tests, and the opt-in live test.
- Works under both the v2 and v3 agent engines; no settings change for the user.
