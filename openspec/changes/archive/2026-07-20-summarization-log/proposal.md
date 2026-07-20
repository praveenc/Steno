## Why
Summarization runs best-effort and every failure is caught and shown only as a
transient in-memory status that disappears when the user navigates away. There
is no persistent record, so it is impossible to see after the fact whether a
given transcript was summarized or why it failed. Real-world debugging (a bad
key, no model access, a too-short transcript) becomes guesswork.

## What Changes
- Write an append-only JSON Lines log of every summarization attempt (one line
  per attempt) at every terminal outcome of the pipeline: success, skip,
  not-configured, and failure. Each line records the time, the transcript file
  name, the provider family and model, the outcome, a short detail for skips and
  failures, the written note file name on success, and the elapsed milliseconds.
- Logging is best-effort and never blocks, delays, or breaks summarization or
  capture, matching the existing pipeline contract.
- The log lives under Steno's base directory (~/.steno/logs/summarization.jsonl),
  reachable from a terminal.
- Add a Settings control to reveal the log in Finder.

## Impact
- Affected specs: transcript-summarization (new attempt-logging requirement),
  summarization-settings (new reveal-logs control).
- Affected code: new SummarizationLog type; SummarizationCoordinator writes a log
  line per outcome; SummarizationSettingsModel exposes the logs directory;
  SettingsView gains a reveal-logs button.
- No change to transcript or note formats; no new dependencies; MIT-safe (local
  file, transcript file name only, no transcript content).
