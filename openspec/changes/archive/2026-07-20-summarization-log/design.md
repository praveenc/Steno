## Context
The summarization pipeline (SummarizationCoordinator.runPipeline) already catches
every error and records a transient in-memory status. Nothing is persisted, so
failures cannot be diagnosed later. The app keeps all data under a single base
directory (~/.steno); transcripts and summaries already live there.

## Goals
- One durable, human- and machine-readable record per summarization attempt.
- Zero risk to the pipeline: logging is best-effort and side-effect only.
- MIT-safe and privacy-conscious: no transcript content, only the transcript
  file name.

## Decisions
- Format: JSON Lines (one JSON object per line). Appendable, greppable, and
  trivially parsed. Keys are sorted and dates are ISO8601 for stable output.
- Location: ~/.steno/logs/summarization.jsonl, derived from
  StenoPaths.baseDirectory, consistent with the other stores.
- Injection: the coordinator takes a logsDirectory closure (like notesDirectory)
  so tests write to a temp directory and never touch the real home folder.
- Outcomes recorded: done, failed, skipped, notConfigured. The disabled
  early-return is not logged because it is an intentional configuration, not an
  attempt.
- Reveal, not view: Settings reveals the file in Finder rather than rendering it
  in-app, keeping the surface small.

## Risks
- Unbounded growth: one short line per meeting is negligible for now; rotation is
  a deferred follow-up if it ever matters.
- Main-actor file I/O: a single small append, consistent with how summaries are
  already written on the main actor.
