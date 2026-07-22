## Why

Three robustness gaps in the summarization path, in descending order of severity:

1. No subprocess timeout. Both external-process runners, kiro-cli
   (`KiroCLIProvider.runProcessDefault`) and AWS `credential_process`
   (`AWSCredentialResolver.runProcessDefault`), block on `readDataToEndOfFile()` and
   `waitUntilExit()` with no deadline. If the child hangs (a stuck kiro-cli auth prompt,
   a wedged network call, a credential helper waiting on input), the call never returns.
   Because the coordinator is single-flight, that one hung job stalls the entire
   summarization queue forever: no later transcript, automatic or manual, is ever
   processed, and the status is stuck on "summarizing". Capture is unaffected, but
   summarization is dead until relaunch.

2. The pending queue is not deduplicated. `SummarizationCoordinator.summarize` appends
   every request unconditionally. Automatic-on-end, a manual "Summarize" click, and a
   Notes re-summarize can enqueue the same transcript two or three times, each of which
   runs a full, billable model call and rewrites the same note.

3. `credential_process` is split on spaces. `command.split(separator: " ")` mangles any
   credential_process whose executable path contains a space or whose arguments are
   quoted (common with wrapper scripts and SSO helpers), producing a wrong argv and a
   confusing failure.

## What Changes

- Add a bounded timeout to both subprocess runners. When the child exceeds the timeout it
  is terminated and the call throws a clear error, so a hung child fails one job instead
  of stalling the queue. The timeout is generous (summarization legitimately takes tens
  of seconds) but finite.
- Deduplicate the pending queue by transcript URL: a transcript already queued or
  currently running is not enqueued again, so repeated triggers collapse to one run.
- Tokenize `credential_process` with shell-style parsing that honors quoting, instead of
  a naive space split.
- No change to provider selection, auth, note format, or capture.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `transcript-summarization`: the pipeline SHALL bound external process calls with a
  timeout so a hung provider cannot stall summarization, and the single-flight queue
  SHALL NOT enqueue a transcript that is already queued or running.

## Impact

- Code: `KiroCLIProvider.swift` and `AWSCredentialResolver.swift` (timeout in the process
  runners), `SummarizationCoordinator.swift` (queue dedup), `AWSCredentialResolver.swift`
  (command tokenization).
- Tests: a runner that exceeds the timeout throws rather than hanging; a duplicate
  enqueue runs the pipeline once; a quoted/spaced credential_process command tokenizes
  correctly.
- No change to settings, persisted files, or the capture path.
