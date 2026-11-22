## 1. Spec

- [x] 1.1 Add "Meeting header in the summarization request" to the `transcript-summarization` delta
- [x] 1.2 `openspec validate add-prompt-duration --strict`

## 2. Tests first

- [x] 2.1 In `SummarizationProviderTests`, assert a 65 minute request's header contains `Duration: 1h 05m` before `Transcript:`; watch it fail
- [x] 2.2 Assert a request with no duration, and one with 30 seconds, has no `Duration:` line
- [x] 2.3 Assert the instruction's Appendix asks for metadata from the meeting header

## 3. Code

- [x] 3.1 `SummaryPrompt.userContent` appends `Duration: <durationLabel>` when the duration is at least 60 seconds
- [x] 3.2 Reword the Appendix instruction to "from the meeting header or the transcript"
- [x] 3.3 Fault-inject: dropping the 60 second floor fails 2.2

## 4. Verify and ship

- [x] 4.1 `Scripts/swift.sh build -Xswiftc -warnings-as-errors` and `Scripts/swift.sh test` pass
- [x] 4.2 No em dash or en dash in any touched file
- [x] 4.3 Archive the change and commit
