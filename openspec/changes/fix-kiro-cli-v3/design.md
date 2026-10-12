## Context

Steno runs `kiro-cli chat --no-interactive --model <alias> --trust-tools= "<prompt>"` from `~/.steno/.kiro-cwd`.
kiro-cli 2.29.1 with `chat.agentEngine = v3` fails that command with exit 4 and `agent "default" not found`; with `--agent-engine v2` it succeeds, and v2 is being deprecated.
Measured on 2026-10-12 from `~/.steno/.kiro-cwd`: no `--agent` exits 4 under v3; `--agent kiro_default` exits 4; a user agent exits 0 but some user agents carry tools and MCP servers; a workspace agent with no tools exits 0 under both v3 and v2.

On this machine kiro-cli is an AIM sandbox shim (`aim sandbox --client kiro-cli`), which injects its `creds-agent` MCP server into every agent file it loads, including Steno's, and restores it after the run.
That was observed with the full user PATH; with a minimal PATH, `aim` is not on PATH, the shim runs kiro-cli directly, and the file stays tool-less.
The installed app launched on 2026-10-12 inherited the full user PATH, so its runs went through the sandbox and the file carried `creds-agent` after each one; the three summaries that day still succeeded.

## Goals / Non-Goals

**Goals:** summaries work under the v3 engine without changing the user's kiro-cli settings, and still work under v2.

**Non-Goals:** controlling AIM's agent-file injection, which is outside Steno; choosing a kiro-cli engine for the user.

## Decisions

1. **Name a Steno-owned workspace agent, not the user's default or a global agent.**
   A global agent could be edited or replaced by the user or by tooling; a workspace agent in Steno's own working directory is discovered only by Steno's runs.
   `kiro_default` does not resolve under v3, and depending on any user agent would pull in its tools and MCP servers.
2. **The agent declares no tools, no allowed tools, empty permission rules, and no MCP servers.**
   `--trust-tools=` stays: the agent and the trust set both grant nothing.
   The empty `permissions` matches the universal format kiro-cli's auto-upgrade writes, so kiro-cli does not reformat the file and drop a `.bak` beside it on each run (observed before this was added).
3. **Write the file on every run only when it differs.**
   A stale, edited, or tool-injected copy is replaced before kiro-cli reads it; an identical one is left untouched.

## Risks / Trade-offs

- [kiro-cli changes its agent-file schema again] -> The live test (`STENO_LIVE_KIRO_TRANSCRIPT=<path> Scripts/swift.sh test --filter KiroCLIProviderLiveTests`) detects it in minutes.
- [AIM's sandbox injects `creds-agent` into the agent and its `allowedTools` when `aim` is on Steno's PATH, which happens in practice] -> Steno rewrites the file before each run and passes `--trust-tools=`, and the prompt needs no tools, but within that run the injected AIM credentials server is available to the model. Bypassing the shim (running the kiro-cli binary inside `Kiro CLI.app` directly) would avoid it, but it also skips AIM's sandbox, which the toolbox install routes kiro-cli through on purpose; that is a decision for the user, not this fix.
