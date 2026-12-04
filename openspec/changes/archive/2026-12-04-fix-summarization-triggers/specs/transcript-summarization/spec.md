## MODIFIED Requirements

### Requirement: Summarization triggers
Steno SHALL trigger summarization automatically the moment a capture session ends, if summarization is enabled and configured and the transcript meets a configured minimum length, and SHALL enforce a single-flight guard so at most one summarization runs at a time. Steno SHALL also backfill saved transcripts that lack a summary at launch, only when summarization is in automatic mode, and SHALL run that backfill at most once per launch, however often the main window reopens. Steno SHALL offer a manual action to summarize a saved transcript on demand. When summarization is off, a summarization request SHALL NOT run the provider and SHALL record a visible skipped status "Summaries are off" and one skipped log line with that reason. The automatic-on-end trigger SHALL summarize each finalized transcript with the context (title, platform, and start) of the session that produced it, even when another capture session begins in the same capture cycle, so a transcript is never summarized with a different meeting's context. The single-flight queue SHALL NOT enqueue a transcript that is already queued or currently running, so repeated triggers for the same transcript run the pipeline at most once.

#### Scenario: Automatic summarization on session end
- **WHEN** a capture session ends and its transcript is saved, summarization is enabled and configured, and the transcript meets the minimum length
- **THEN** Steno summarizes that transcript without further user action

#### Scenario: Summarized with its own meeting's context on a switch
- **WHEN** one capture session ends and a different meeting's session begins in the same capture cycle
- **THEN** Steno summarizes the finalized transcript with the ending session's title, platform, and start, not the newly started session's

#### Scenario: Trivially short transcript skipped
- **WHEN** a saved transcript is shorter than the configured minimum length
- **THEN** Steno does not summarize it and records a skipped status

#### Scenario: Single-flight guard
- **WHEN** a summarization is already running and another session ends
- **THEN** Steno does not start a second concurrent summarization and processes the new transcript after the running one completes

#### Scenario: Duplicate enqueue runs once
- **WHEN** the same transcript is triggered for summarization again while it is already queued or running
- **THEN** Steno does not enqueue a second run for that transcript and the pipeline runs at most once for it

#### Scenario: Launch-time backfill
- **WHEN** Steno launches in automatic mode and finds saved transcripts that have no corresponding summary file
- **THEN** Steno summarizes those transcripts subject to the same enablement, configuration, and minimum-length rules

#### Scenario: Manual launch does not backfill
- **WHEN** Steno launches in manual or off mode with saved transcripts that have no summary file
- **THEN** Steno summarizes none of them and writes no log line for them

#### Scenario: Reopening the window does not backfill again
- **WHEN** the user closes the main window and reopens it from the menu bar during the same launch
- **THEN** Steno does not run backfill again and adds no log line for it

#### Scenario: A Summarize press while off says why
- **WHEN** summarization is off and a summarization request reaches the pipeline
- **THEN** Steno writes no note, shows the status "Summaries are off", and logs one skipped line with that reason

#### Scenario: Manual summarization on demand
- **WHEN** the user invokes the manual summarize action for a saved transcript
- **THEN** Steno runs the summarization pipeline for that transcript regardless of the automatic setting
