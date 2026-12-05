## Context

`SummarizationLog.record` appends one JSON line with `seekToEnd`.
The only reader is the Settings control that reveals the live file in Finder, so no reader needs the rotated copy.

## Decisions

- Rotate before the append, checking the live file's size: a file at or over the cap is renamed, so the live file never exceeds the cap plus one line and no line is split across the two files.
- Keep exactly one old copy (`summarization.1.jsonl`): the older copy is removed before the rename.
- Rotation failures are swallowed like every other log failure.
- Transcripts keep their whole-file atomic rewrite: the revision merge edits earlier lines, and the largest transcript (381 KB) rewrites in 0.5 ms.

## Risks

- History older than one rotation is dropped; at roughly 300 bytes per line that is several thousand attempts.
