## 1. Provider

- [x] 1.1 Reproduce: `kiro-cli chat --no-interactive` exits 4 under `chat.agentEngine = v3` from `~/.steno/.kiro-cwd`; a tool-less workspace agent exits 0 under v3 and v2
- [x] 1.2 Tests first (failed to compile, then failed): `--agent steno-summarizer` is passed; the agent file has no tools, allowed tools, permission rules, or MCP servers; an edited file is restored
- [x] 1.3 `KiroCLIProvider`: `agentName`, `agentDefinition`, `--agent`, and write-if-different in `workingDirectory`
- [x] 1.4 Fault-inject: drop `--agent`; skip the write; grant a tool; each fails a test
- [x] 1.5 Opt-in live test against the installed kiro-cli, skipped by default

## 2. Verify

- [x] 2.1 Live, v3, the user's full PATH: the 42 KB transcript (230 s) and the 381 KB transcript (344 s) summarize; with `--agent` removed the same run exits 4
- [x] 2.2 Live, v3, the minimal PATH a Finder-launched app gets: summarizes (179 s), the agent file stays tool-less, and no `.bak` is left
- [x] 2.3 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; `summarization.jsonl` unchanged by the suite
- [x] 2.4 Install the bundle and summarize the 2026-10-12 Zoom meetings from the app (three `done` entries, 155 s, 215 s, 167 s)
