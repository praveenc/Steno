## Context

`TranscriptWriter` currently opens one `FileHandle(forWritingTo:)` at session start and
keeps it for the session's life. `rewrite(_:)` seeks to 0, writes the full payload, and
truncates to the payload length. Production uses only `rewrite` (from
`CaptureEngine.ingest`); `append` exists but is exercised only by tests.

The in-place rewrite is the durability hole: the on-disk file passes through an
inconsistent intermediate state on every poll. macOS offers an atomic file replace
(`Data.write(to:options: .atomic)`, and `FileManager.replaceItemAt`) that writes a temp
file and renames it into place, and rename within a directory is atomic on APFS. Using
that makes each transcript update all-or-nothing.

## Goals / Non-Goals

**Goals:**
- Guarantee the transcript path always resolves to a complete file: the prior full state
  or the new full state, never a partial overwrite.
- Preserve exact output: same bytes, same trailing-newline behavior, same filename.
- Keep the change local to `TranscriptWriter`; callers are unchanged.

**Non-Goals:**
- Not switching capture back to append-only (progressive-build collapse legitimately
  rewrites a line in place, so the file must mirror the deduplicated state).
- Not adding fsync/hardening beyond atomic replace; the goal is "never a torn file", not
  "survives a power cut mid-fsync with a guaranteed generation".
- Not changing the poll cadence or the accumulator.

## Decisions

### Atomic replace via `Data.write(options: .atomic)`
`rewrite(_:)` builds the payload exactly as today (`text + "\n"` when non-empty, else
empty) and writes it with `try Data(...).write(to: url, options: .atomic)`. Foundation's
atomic option writes to a temporary file in the same directory and renames it onto `url`,
so a reader either sees the old file or the new file. This replaces the
seek/write/truncate trio and inherently truncates (the new file is exactly the payload
length), so the stale-tail case is covered for free.

### Drop the long-lived write handle for the rewrite path
Because atomic replace swaps the underlying inode, a persistent `FileHandle` opened at
init would point at the pre-replace file after the first rewrite and silently stop
affecting the visible transcript. So the writer no longer holds a handle for `rewrite`.
The file is still created at init (so the "one file per session" contract and the
reveal-in-Finder affordance hold immediately), and each `rewrite` is a standalone atomic
write to `url`.

### Keep `append` working for its tests
`append` is not used in production but is covered by `TranscriptWriterTests`. It is
reimplemented without a persistent handle too: read-modify-write is overkill, so `append`
opens a handle, seeks to end, writes, and closes within the call. This keeps its
behavior (accumulating lines, empty append is a no-op) and its tests green, while
removing the shared mutable handle that the atomic rewrite would otherwise invalidate.

### `close()` becomes a no-op-safe cleanup
With no persistent handle, `close()` has nothing to close. It stays as a method (callers
invoke it) and simply does nothing, or removes a zero-byte file if one was created but
never written. Simplest correct choice: keep it as a no-op so the "empty session leaves
an empty file" behavior is unchanged and callers need no edits.

## Risks / Trade-offs

- Per-rewrite temp file + rename is slightly more I/O than an in-place write. At a ~1.5s
  cadence over a meeting this is negligible, and it buys atomicity. A later optimization
  (only rewrite when a line was replaced in place, append otherwise) can reduce rewrite
  frequency, but that is out of scope here and tracked under the notes-perf change.
- Atomic replace changes the file's inode on each write. Anything holding the file open
  by descriptor (not by path) would not see updates. Nothing in Steno does; readers open
  by path each time. External editors watching the path re-read on change, which is the
  desired behavior.
- `.atomic` writes into the same directory; the transcripts directory is Steno-owned and
  created at init, so there is no cross-volume rename concern.
