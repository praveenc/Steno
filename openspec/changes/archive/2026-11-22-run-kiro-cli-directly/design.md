## Context

`KiroCLIProvider.resolveBinaryPath` returns the first `kiro-cli` on PATH, else `~/.toolbox/bin/kiro-cli`.
On this Mac both lead to the sandbox: `~/.local/bin/kiro-cli` links to `~/.toolbox/tools/kiro-cli/3.5.0/sandbox/kiro-cli`, and `~/.toolbox/bin/kiro-cli` is `toolbox-exec`, which also produced backups in a test with a bare launchd PATH.
The shim script resolves its own symlinks, sets `KIRO_CLI_PATH` to `<bundle>/kiro-cli` (the 422 MB universal Mach-O), and runs `aim sandbox --client kiro-cli` when `aim` is on PATH, else that executable.
The `aim` sandbox (`com.amazon.aim.sandbox.CredsAgentConfigManager`) adds its `creds-agent` server to agent files and records each one in `~/.kiro/settings/aim-creds-agent-permissions-state.json`.
Running the bundled executable directly was tested: it exits 0, answers, and touches nothing aim-related.
It still auto-upgrades an agent file that has no permission rules (adding an `fs_read` allow for `./**` and a `kiroUpgrade` block, and saving a `.bak`), but leaves a file with a single `fs_read` deny rule unchanged under both the v2 and v3 engines.
A canary test confirmed the model could not read a file in the working directory with either form.

## Goals / Non-Goals

**Goals:**

- Steno's agent reaches kiro-cli exactly as Steno wrote it, with no tools and no MCP servers.
- No backup file per run.
- The model writes the note from the prompt, without loading skills.

**Non-Goals:**

- Changing kiro-cli's or aim's global configuration.
- Running kiro-cli without the user's login or model access.

## Decisions

- **Follow the shim's `KIRO_CLI_PATH` target rather than hardcoding a toolbox path.**
  The provider reads the first two bytes of the resolved file; if they are `#!`, it is a launcher, and the provider resolves the script's real path (through symlinks) and uses `<script dir>/../kiro-cli` when that file is executable, which is what the script itself computes.
  An executable `KIRO_CLI_PATH` in Steno's environment wins, as it does in the script.
  Alternative: hardcode `~/.toolbox/tools/kiro-cli/<version>/kiro-cli`; it lost because the version changes on every toolbox update.
  Alternative: unset `aim` from the child's PATH; it lost because the MCP servers and hooks the user configures may need `aim`, and because it hides the dependency in an environment tweak.
- **A deny rule for `fs_read` instead of an empty rule list.**
  It is the smallest agent kiro-cli accepts unchanged, and it states the intent.
  Alternative: write the auto-upgraded form (with its `kiroUpgrade` fingerprint); it lost because the fingerprint is kiro-cli's internal hash and it grants `fs_read`.
- **Forbid tools in the prompt.**
  It is the only lever that reaches `load_resource`, and it also helps the other providers stay on the transcript.
  Alternative: `chat.disableInheritingDefaultResources`; it lost because it did not remove the loader in a test and changes every custom agent the user runs.
- **Back up and delete the existing backups once, outside the code.**
  They are copies of a Steno-generated file (two distinct contents) and of aim-managed agents, so nothing unique is lost; the zip keeps them anyway.

## Risks / Trade-offs

- [A future shim changes its layout] → If `<script dir>/../kiro-cli` is missing or not executable, the provider uses the script as found, which is today's behavior.
- [Bypassing the sandbox drops its credential isolation for kiro-cli] → Steno's agent has no tools, so there is nothing for the sandbox to scope; kiro-cli's own login still applies.
- [The model ignores the no-tools rule] → The deny rule still blocks file reads; a loaded skill costs time but cannot change Steno's files.
