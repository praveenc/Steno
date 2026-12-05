## 1. Spec

- [x] 1.1 MODIFIED delta of "Consistent shell status presentation" naming the no-captions state
- [x] 1.2 `openspec validate sync-shell-status-states --strict`

## 2. Tests

- [x] 2.1 Add `noCaptions` to `menuBarSymbols` and `accessibleStatePresentation` in `Tests/StenoTests/AppShellTests.swift`
- [x] 2.2 Fault-inject: give `noCaptions` the recording symbol and confirm `menuBarSymbols` fails, then restore
