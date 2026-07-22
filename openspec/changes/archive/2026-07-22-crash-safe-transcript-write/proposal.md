## Why

The capture engine rewrites the whole transcript file on every poll that changes
the deduplicated state (roughly every 1.5s while a meeting is live). `TranscriptWriter.rewrite`
does this in place on the open file handle: `seek(0)`, `write(payload)`, then
`truncate(atOffset:)`. That sequence is not atomic. If the process is killed, the machine
loses power, or the disk fills between the `write` starting and the `truncate` finishing,
the file is left partially overwritten: the head is the new content, the tail is stale
bytes from the previous longer state, or a short write leaves a truncated body. The
casualty is the entire meeting's transcript, corrupted on the last write rather than a
single lost line.

Because `rewrite` runs on the live file, there is no moment where a reader (a concurrent
summarize, a backfill, the user opening the file) is guaranteed to see a whole transcript
rather than a half-rewritten one.

## What Changes

- `TranscriptWriter.rewrite` writes the new content to a sibling temporary file and then
  atomically replaces the transcript with it, so the transcript path always points at a
  complete file: either the previous full state or the new full state, never a partial
  overwrite.
- The writer no longer holds a persistent file handle open across the whole session for
  the rewrite path; each rewrite is a self-contained atomic replace. The `append` mode
  (used only by tests today) is kept working.
- No change to file location, name, contents, the sidecar, or the capture cadence. The
  transcript a reader sees is byte-identical to today; only the durability of the write
  changes.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `meeting-capture`: the transcript file output SHALL be updated atomically, so an
  interrupted write never leaves a partially written transcript on disk.

## Impact

- Code: `Sources/StenoCore/Capture/TranscriptStore.swift` (the `TranscriptWriter.rewrite`
  implementation, and how the writer manages its handle).
- Tests: add coverage that a rewrite to shorter content yields exactly the new content
  (no stale tail), that repeated rewrites round-trip, and that a reader never sees a
  mixed old/new file (asserted via the atomic-replace contract).
- No change to settings, the session lifecycle, or summarization.
