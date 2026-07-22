## MODIFIED Requirements

### Requirement: Best-effort summarization pipeline
Steno SHALL run summarization as a best-effort pipeline that reads a transcript, calls the provider, renders Markdown, and writes one summary file, and that SHALL NOT block, delay, or fail the capture of transcripts under any error. When the pipeline invokes an external process (a local CLI provider or a credential helper), it SHALL bound that process with a timeout and SHALL terminate a process that exceeds it, recording a failure, so a hung external process cannot stall summarization indefinitely.

#### Scenario: Successful summarization writes one file
- **WHEN** the pipeline runs successfully for a transcript
- **THEN** exactly one summary file is written for that transcript in the summaries directory

#### Scenario: Provider failure does not affect capture
- **WHEN** the provider fails (no key, no model access, a network error, or a decode failure)
- **THEN** no summary file is written, the failure is recorded as a status, and the transcript and capture are unaffected

#### Scenario: Summarization is skipped when unconfigured
- **WHEN** summarization is enabled but no usable provider configuration is present
- **THEN** the pipeline skips cleanly and records a not-configured status without error

#### Scenario: A hung external process times out
- **WHEN** an external process invoked by the pipeline does not exit within the configured timeout
- **THEN** Steno terminates the process and records a failure, and later summarizations still run

### Requirement: Summarization triggers
Steno SHALL trigger summarization automatically the moment a capture session ends, if summarization is enabled and configured and the transcript meets a configured minimum length, and SHALL enforce a single-flight guard so at most one summarization runs at a time. Steno SHALL also backfill saved transcripts that lack a summary at launch, and SHALL offer a manual action to summarize a saved transcript on demand. The automatic-on-end trigger SHALL summarize each finalized transcript with the context (title, platform, and start) of the session that produced it, even when another capture session begins in the same capture cycle, so a transcript is never summarized with a different meeting's context. The single-flight queue SHALL NOT enqueue a transcript that is already queued or currently running, so repeated triggers for the same transcript run the pipeline at most once.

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
- **WHEN** Steno launches and finds saved transcripts that have no corresponding summary file
- **THEN** Steno summarizes those transcripts subject to the same enablement, configuration, and minimum-length rules

#### Scenario: Manual summarization on demand
- **WHEN** the user invokes the manual summarize action for a saved transcript
- **THEN** Steno runs the summarization pipeline for that transcript regardless of the automatic setting
