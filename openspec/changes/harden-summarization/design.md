## Context

Both subprocess runners share a shape: on a background queue they wire stdout/stderr
pipes, `try process.run()`, then `readDataToEndOfFile()` on stdout and `waitUntilExit()`,
resuming a checked continuation with the output or a thrown error. Neither imposes a
deadline, so a child that never exits (or never closes stdout) blocks the continuation
indefinitely. The coordinator's `summarize` drains `pending` serially under a `draining`
flag; an await that never returns freezes the drain loop, and `draining` stays true, so
nothing else runs.

The `credential_process` command arrives as one string from the AWS config file and is
currently `command.split(separator: " ")`. AWS treats this value as a shell-style command
line; the SDKs tokenize it honoring quotes.

## Goals / Non-Goals

**Goals:**
- A hung child process fails its own job within a bounded time and frees the queue.
- Repeated triggers for the same transcript run the pipeline once.
- `credential_process` with quoted arguments or a spaced path tokenizes correctly.
- Keep the changes local and unit-testable through the existing injection seams
  (`runProcess`, the coordinator's queue).

**Non-Goals:**
- Not changing the timeout into a user setting; a sensible fixed default is enough.
- Not adding ret/retry or backoff.
- Not reworking the single-flight design; only its enqueue guard.
- Not touching HTTP providers (URLSession already supports its own timeouts and is not
  the hang risk here).

## Decisions

### Bounded subprocess timeout via a watchdog
Add a `timeout: TimeInterval` (default 180s) to both `runProcessDefault` closures.
Inside the background work, after `process.run()`, schedule a watchdog on a timer/queue
that, if it fires before the process exits, calls `process.terminate()` (SIGTERM) and, if
still running a short grace later, `process.interrupt()`/SIGKILL as a fallback. When the
watchdog terminates the child, the continuation resumes throwing
`SummarizationError.noAccess("... timed out after \(timeout)s ...")`. A normal exit
cancels the watchdog and resumes as today. The continuation is resumed exactly once,
guarded by an atomic flag so a race between natural exit and the watchdog cannot
double-resume.

180s is chosen because a large-transcript summarization through kiro-cli can legitimately
run over a minute; the timeout is a safety net for a truly stuck child, not a tight SLA.
It is a parameter so tests can pass a tiny value and assert the timeout path.

### Terminate cleanly, drain pipes safely
Terminating the child closes its pipe ends, so the `readDataToEndOfFile` calls return and
the stderr-draining group completes; the watchdog path waits for that unblocking before
resuming, reusing the existing `DispatchGroup` discipline so no reader is left dangling.

### Queue dedup by URL in the coordinator
`summarize(url:context:)` checks whether `url` is already the running job or present in
`pending` before appending. Track the in-flight job's URL (a `runningURL: URL?` set around
`runPipeline`) plus the `pending` URLs. If the URL is already known, return without
enqueuing a duplicate. Backfill already filters by "has no note", so it is unaffected;
this guard covers the auto + manual + re-summarize overlap. Re-summarizing a transcript
whose run already finished still works, because once complete it is neither running nor
pending.

### Shell-style tokenization for credential_process
Replace `command.split(separator: " ")` with a small tokenizer that splits on whitespace
but keeps single- and double-quoted spans together and unwraps the quotes. This is enough
for real credential_process values (quoted paths, quoted args) without pulling in a full
shell grammar. The tokenizer is a pure function, unit tested directly.

## Risks / Trade-offs

- A fixed 180s timeout could, in theory, cut off an extraordinarily long legitimate run.
  Mitigated by making it generous and parameterized; if real usage shows longer runs it
  can be raised or exposed as a setting later.
- Killing a child mid-flight leaves no partial output; the job is reported failed and can
  be retried manually. This is the desired behavior over an indefinite hang.
- Queue dedup changes observable behavior slightly: a second manual "Summarize" while one
  is already queued for the same transcript is now a no-op rather than a second run. That
  is the intended fix (it was wasteful and produced identical output), and re-summarize
  after completion is unaffected.
- The tokenizer is intentionally minimal (quotes and whitespace, no variable expansion or
  escapes). credential_process values are command lines, not shell scripts, so this
  matches AWS's own handling closely enough; documented as a deliberate limit.
