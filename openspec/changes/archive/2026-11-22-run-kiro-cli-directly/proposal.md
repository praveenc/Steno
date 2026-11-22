## Why

Steno's kiro-cli summaries are meant to run a tool-less agent, but on this Mac they run with tools, and every run leaves a backup file.
`kiro-cli` on PATH is the toolbox shim (`~/.toolbox/tools/kiro-cli/3.5.0/sandbox/kiro-cli`, a 17-line bash script) that re-runs kiro-cli inside `aim sandbox`.
On each run the sandbox rewrites `steno-summarizer.json` to add a `creds-agent` MCP server, `@creds-agent` in `tools` and `allowedTools`, and an allow rule for it, then saves the original as `.bak.N`.
kiro-cli's agent auto-upgrade then adds an `fs_read` allow rule for `./**`.
`~/.steno/.kiro-cwd/.kiro/agents/` holds 126 such backups, with one more per summary.
Of the 132 Steno summary sessions in `~/.kiro/sessions`, 128 called a tool: `disclose_context` 89 times, `load_resource` 32 times, and `fetch_cloud_config` 27 times, nearly all to load the user's `notebuddy-writer` skill.
The median run took 78 s with tool calls and 50 s without (only 4 runs had none, so the comparison is rough).
The shim alone adds about 1.3 s per run (7.8 s against 6.5 s for the same one-line prompt).

## What Changes

- When the resolved `kiro-cli` is the toolbox launcher script, Steno runs the executable that script names (`KIRO_CLI_PATH`, the bundle's `kiro-cli`) instead.
- Steno's agent file carries one rule denying `fs_read` everywhere, which is the form kiro-cli's auto-upgrade leaves alone; with no rules, kiro-cli rewrites the file and adds an `fs_read` allow rule.
- The shared instruction tells the model to call no tool and load no skill or resource.
  kiro-cli has no per-agent switch that removes `load_resource` or the skill list (tested: an empty `resources`, `disableInheritingDefaultResources` as an agent key and as a default setting, `excludedTools`, and a deny rule for it all left it in place).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `transcript-summarization`: "Local kiro-cli summarization provider" bypasses the toolbox shim and names the deny rule; a new requirement keeps the model from calling tools.

## Impact

- `Sources/StenoCore/Summarize/KiroCLIProvider.swift`: binary resolution and the agent definition.
- `Sources/StenoCore/Summarize/SummarizationProvider.swift`: one instruction rule.
- `Tests/StenoTests/KiroCLIProviderTests.swift` and `SummarizationProviderTests.swift`.
- `ModelCatalog` uses the same resolution, so the model list also skips the sandbox.
- Outside the repository: the existing `.bak` files are backed up and removed once (task 5).
