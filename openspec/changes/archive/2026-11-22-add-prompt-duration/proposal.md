## Why

The coordinator sets `SummarizationRequest.duration` from the meeting context (the persisted sidecar duration or the caption-timestamp span), but `SummaryPrompt.userContent` never sends it.
The prompt asks the model to put the meeting's duration in the Appendix "when present in the transcript", and a transcript never states its own length, so every note either omits the duration or guesses it.

## What Changes

- `SummaryPrompt.userContent` adds a `Duration:` line to the meeting header when the request carries a duration of at least a minute, formatted like the meeting list ("45m", "1h 05m").
- The Appendix instruction asks for metadata from the meeting header or the transcript, so the model uses the header line.
- With no duration, the header is unchanged.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `transcript-summarization`: a new requirement, "Meeting header in the summarization request", defines the header lines sent before the transcript, including the optional duration.

## Impact

- `Sources/StenoCore/Summarize/SummarizationProvider.swift`: `userContent` and one sentence of the instruction.
- `Tests/StenoTests/SummarizationProviderTests.swift`: header tests for a request with and without a duration.
- Every provider receives the extra line; none parses the header, so no provider code changes.
