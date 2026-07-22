## 1. Make the rewrite atomic

- [x] 1.1 Reimplement `TranscriptWriter.rewrite` to write the payload with an atomic replace (`Data.write(to:options:.atomic)`) instead of seek/write/truncate on a live handle
- [x] 1.2 Remove the persistent write handle from the rewrite path; still create the file at init so the one-file-per-session and reveal affordances hold immediately
- [x] 1.3 Reimplement `append` without a shared persistent handle (open, seek to end, write, close within the call) so its existing tests keep passing
- [x] 1.4 Keep `close()` as a safe no-op so callers need no change

## 2. Tests

- [x] 2.1 Extend `TranscriptWriterTests`: a rewrite to shorter content yields exactly the new content (no stale tail)
- [x] 2.2 Repeated rewrites round-trip to the final state, and an empty rewrite yields an empty file
- [x] 2.3 Confirm the existing append tests still pass unchanged
- [x] 2.4 Confirm the capture-engine transcript tests (ordered write, sidecar) still pass

## 3. Verify and ship

- [x] 3.1 `swift build` and `swift test` green on the host
- [ ] 3.2 Sensitive-file check, then commit inside the git-ops container with a conventional message
- [ ] 3.3 Archive the change and update STATUS.md
