## 1. Spec

- [x] 1.1 Modify "Local kiro-cli summarization provider" (shim bypass, deny rule) and add "Summaries answer from the transcript alone"
- [x] 1.2 `openspec validate run-kiro-cli-directly --strict`

## 2. Reproduce

- [x] 2.1 Show that one run through the shim adds `creds-agent` to the agent file and leaves a `.bak`
- [x] 2.2 Show that the bundled executable with a deny-rule agent leaves the file unchanged and no `.bak`, under v2 and v3

## 3. Tests first

- [x] 3.1 A fixture launcher script under a temp `sandbox/` directory, linked from a temp PATH entry, resolves to the sibling `kiro-cli` executable
- [x] 3.2 A real executable and a launcher with no sibling executable both resolve as found
- [x] 3.3 The agent file has no tools, no MCP servers, and exactly one `fs_read` deny rule
- [x] 3.4 The instruction forbids tools and skills

## 4. Code

- [x] 4.1 `resolveBinaryPath` follows a launcher script to its bundled executable
- [x] 4.2 `agentDefinition` carries the deny rule
- [x] 4.3 The instruction gains the no-tools rule

## 5. Clean up existing backups

- [x] 5.1 Zip `~/.steno/.kiro-cwd/.kiro/agents/*.bak*` and `~/.kiro/agents/*.bak*` into `~/.steno/kiro-bak-backup-2026-11-22/`, verify the zips list every file, then delete the originals

## 6. Verify and ship

- [x] 6.1 `Scripts/swift.sh build -Xswiftc -warnings-as-errors` and `Scripts/swift.sh test` pass
- [x] 6.2 `KiroCLIProviderLiveTests` passes on a synthetic transcript, leaves no `.bak`, and its session shows no tool call
- [x] 6.3 No em dash or en dash in any touched file
- [x] 6.4 Archive, commit, rebuild and install the app (rebuild and install follow the merge)
