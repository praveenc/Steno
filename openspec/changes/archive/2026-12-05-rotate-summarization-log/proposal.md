## Why

The summarization log at `~/.steno/logs/summarization.jsonl` is appended on every attempt and never rotated, so it grows without bound.

## What Changes

- Before an append, a log at or over 1 MB (1,048,576 bytes) is renamed to `summarization.1.jsonl`, replacing an older copy, and a new log starts.
- One old copy is kept; rotation stays best-effort and never blocks summarization.

## Impact

- `Sources/StenoCore/Summarize/SummarizationLog.swift`
- Spec: `transcript-summarization`, requirement "Summarization attempt logging"
