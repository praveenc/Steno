## 1. Log type
- [x] 1.1 Add SummarizationLogEntry and a best-effort append-only SummarizationLog
      (JSON Lines under ~/.steno/logs), with a default directory derived from the
      base dir.

## 2. Pipeline
- [x] 2.1 Record one log line at every terminal outcome in the coordinator
      pipeline (done, failed, skipped, notConfigured), best-effort, with an
      injectable logs directory.

## 3. Settings
- [x] 3.1 Expose the logs directory on the settings model and add a reveal-logs
      button to the Settings surface.

## 4. Tests and gates
- [x] 4.1 Add tests for the log append and round-trip and for a log line per
      outcome.
- [x] 4.2 Run the Swift build and tests, the dash lint, and openspec validate.
