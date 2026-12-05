## 1. Spec

- [x] 1.1 MODIFIED delta of "Summarization attempt logging" describing the 1 MB rotation
- [x] 1.2 `openspec validate rotate-summarization-log --strict`

## 2. Tests

- [x] 2.1 Add `SummarizationLogRotationPropertyTests` (seeded line sizes: live size bound, one old copy, no lost or split line) and see it fail before the fix
- [x] 2.2 Fault-inject: disable the rotation, then the removal of the older copy, and confirm the test fails each time, then restore

## 3. Implementation

- [x] 3.1 Rotate in `SummarizationLog.record` before the append
- [x] 3.2 Say in the `TranscriptWriter` doc comment why transcripts are rewritten, not appended
