# transcript-summarization Specification

## Purpose
The transcript-summarization capability defines how Steno turns a finished transcript into a Markdown meeting note.
It covers the pluggable provider abstraction and its families (Amazon Bedrock with SigV4, Anthropic, an OpenAI-compatible endpoint, and the local kiro-cli), their authentication, and the settings defaults and migrations they rely on.
It also defines the best-effort pipeline, its triggers, attempt logging, error detail, and the structure of the note it writes.
## Requirements
### Requirement: Pluggable summarization provider
Steno SHALL define a summarization provider abstraction that takes a transcript and its meeting context and returns a structured meeting summary, so that the summarization backend can be selected and swapped without changing the rest of the pipeline.

#### Scenario: A configured provider produces a summary
- **WHEN** the pipeline runs with a selected provider and a transcript
- **THEN** the provider returns a structured meeting summary for that transcript

#### Scenario: The provider is swapped
- **WHEN** a different provider is selected in configuration
- **THEN** the pipeline uses the newly selected provider without any other code change

### Requirement: Provider families and endpoints
Steno SHALL support an OpenAI-compatible provider (for OpenAI, OpenRouter, and any custom OpenAI-compatible endpoint), an Anthropic Messages provider, an Amazon Bedrock runtime provider that signs requests with AWS SigV4, and a local kiro-cli provider that delegates to the kiro-cli command-line tool for both authentication and model access.
The provider family, endpoint base URL, and model SHALL be configuration, not code.

#### Scenario: OpenAI-compatible provider reaches an OpenAI-compatible endpoint
- **WHEN** the OpenAI-compatible provider runs with an OpenAI-compatible endpoint and model
- **THEN** it sends an OpenAI Responses request to that endpoint with the configured model

#### Scenario: Switching endpoints without code changes
- **WHEN** the endpoint base URL, model, and key are changed to a different OpenAI-compatible provider
- **THEN** the same OpenAI-compatible provider reaches that provider without any code change

#### Scenario: Anthropic Messages provider
- **WHEN** the Anthropic Messages provider is selected with a valid configuration
- **THEN** it sends an Anthropic Messages request to the configured endpoint and returns a structured meeting summary

### Requirement: Default and keyless provider paths
The Bedrock runtime SigV4 provider SHALL be the default path for Claude models on AWS Bedrock, because a bearer token does not authenticate for Claude on Bedrock from this app.
The local kiro-cli provider SHALL be available as an alternative that requires no stored key, because kiro-cli owns its own login.

#### Scenario: Bedrock runtime SigV4 provider is the default for Claude on Bedrock
- **WHEN** the default configuration runs with the Claude model on AWS Bedrock
- **THEN** it sends a SigV4-signed InvokeModel request to `bedrock-runtime.<region>.amazonaws.com/model/<model>/invoke` with the native Anthropic body and returns a structured meeting summary

#### Scenario: Local kiro-cli provider summarizes without a stored key
- **WHEN** the kiro-cli provider is selected and the kiro-cli tool is installed and signed in
- **THEN** Steno runs kiro-cli with the summarization prompt and returns a structured meeting summary, with no secret stored in settings

### Requirement: Provider authentication and key handling
Steno SHALL authenticate to a provider either with a bearer token (read from the environment or the macOS Keychain) for the OpenAI-compatible and Anthropic Messages providers, or with AWS SigV4 request signing for the Bedrock runtime provider, using AWS credentials resolved at call time from the environment or a named AWS profile.

#### Scenario: Bearer token supplied from the environment
- **WHEN** the configured key reference points to an environment variable that holds a bearer token
- **THEN** the provider sends the request with that token as a bearer credential and no token is written to settings

#### Scenario: Bedrock runtime authenticates with SigV4 from an AWS profile
- **WHEN** the key reference is an AWS profile and credentials resolve for it
- **THEN** the Bedrock runtime request is signed with SigV4 and no secret is written to settings

#### Scenario: No usable credentials present
- **WHEN** summarization is enabled but no AWS credentials can be resolved for the configured profile
- **THEN** the pipeline records a failure status that names the missing credentials and writes no summary file

### Requirement: Bedrock profile kept apart from bearer keys
The Bedrock runtime provider SHALL take its profile name from the persisted AWS profile setting and SHALL NOT consult the bearer-key resolution path, so a key stored for another provider can never be used as, or echoed as, a profile name.

#### Scenario: A stored key does not leak into the Bedrock profile
- **WHEN** the Bedrock runtime provider is selected while a key is stored in the Keychain and the key reference still points at it
- **THEN** the provider resolves credentials for the persisted AWS profile name, and the stored key value appears in no request, status message, or log entry

### Requirement: No secrets in the settings file
For the local kiro-cli provider, Steno SHALL delegate authentication entirely to kiro-cli's own login and SHALL store no credential of any kind for it.
Steno SHALL NOT persist any secret or long-lived credential in the plaintext settings file: the settings SHALL store only a reference (an environment variable name, a Keychain location, an AWS profile name, or a non-secret kiro-cli sentinel), never the secret.

#### Scenario: kiro-cli provider stores no credential
- **WHEN** the kiro-cli provider is selected
- **THEN** the settings file records only a non-secret sentinel reference and Steno relies on kiro-cli's existing login, writing no token or credential

### Requirement: Meeting summary model and Markdown rendering
Steno SHALL represent a summary as a structured value (title, overview, participants, key points, decisions, action items with optional owners, and follow-ups, with optional topics) and SHALL render that value to Markdown deterministically, so that the on-disk format is owned by Steno rather than by the model.

#### Scenario: Structured summary renders to Markdown
- **WHEN** a structured meeting summary is rendered
- **THEN** the output is Markdown with a stable section layout derived only from the summary's fields

#### Scenario: Empty sections are omitted
- **WHEN** a summary has no items for an optional section
- **THEN** the rendered Markdown omits that section rather than emitting an empty heading

### Requirement: Free-form Markdown note rendering
When a provider returns a free-form Markdown note, Steno SHALL render that note as the body with a single leading title.
Steno SHALL NOT duplicate the participants between the frontmatter and the body.

#### Scenario: Participants appear only in the frontmatter
- **WHEN** a free-form Markdown note that contains a `## Participants` (or `## Attendees`) list is rendered
- **THEN** the participants are recorded in the frontmatter `people:` list and the rendered body does not contain a participants section

#### Scenario: The note has a single title
- **WHEN** a free-form note body opens with a title, whether a bare `# Title` or a blockquoted `> # Title`
- **THEN** the rendered note has exactly one leading title, matching the frontmatter title, with no duplicated heading beneath it

### Requirement: Summarization configuration and defaults
Steno SHALL persist summarization settings (enablement, provider family, endpoint base URL, model, reasoning effort, key reference, automatic-on-end, minimum transcript length, and the summaries directory) with safe defaults, so that summarization can run before a dedicated settings UI exists.

#### Scenario: Disabled by configuration
- **WHEN** summarization is disabled in settings
- **THEN** the pipeline does not call any provider and writes no summary file

### Requirement: Built-in summarization defaults
The defaults SHALL be the Amazon Bedrock runtime endpoint in us-west-2 (`https://bedrock-runtime.us-west-2.amazonaws.com`) with the Bedrock runtime SigV4 provider family, model `global.anthropic.claude-opus-5-5` at high reasoning effort, and an AWS profile key reference.
A settings file that is absent SHALL yield the defaults.

#### Scenario: Defaults apply on first use
- **WHEN** no summarization settings file exists
- **THEN** Steno uses the built-in defaults (Bedrock runtime SigV4 provider, us-west-2, `https://bedrock-runtime.us-west-2.amazonaws.com`, `global.anthropic.claude-opus-5-5`, high reasoning effort, AWS profile reference) and does not fail

### Requirement: Damaged summarization settings fail closed
A settings file that exists but cannot be read or decoded SHALL yield the defaults with summarization disabled, so a damaged file can never re-enable automatic transmission that the user had turned off.

#### Scenario: A damaged settings file fails closed
- **WHEN** the settings file exists but is not valid JSON for the settings shape
- **THEN** Steno loads the defaults with summarization disabled, calls no provider, and does not overwrite the damaged file

### Requirement: Best-effort summarization pipeline
Steno SHALL run summarization as a best-effort pipeline that reads a transcript, calls the provider, renders Markdown, and writes one summary file, and that SHALL NOT block, delay, or fail the capture of transcripts under any error.

#### Scenario: Successful summarization writes one file
- **WHEN** the pipeline runs successfully for a transcript
- **THEN** exactly one summary file is written for that transcript in the summaries directory

#### Scenario: Provider failure does not affect capture
- **WHEN** the provider fails (no key, no model access, a network error, or a decode failure)
- **THEN** no summary file is written, the failure is recorded as a status, and the transcript and capture are unaffected

#### Scenario: Summarization is skipped when unconfigured
- **WHEN** summarization is enabled but no usable provider configuration is present
- **THEN** the pipeline skips cleanly and records a not-configured status without error

### Requirement: External process timeout
When the pipeline invokes an external process (a local CLI provider or a credential helper), it SHALL bound that process with a timeout and SHALL terminate a process that exceeds it, recording a failure, so a hung external process cannot stall summarization indefinitely.

#### Scenario: A hung external process times out
- **WHEN** an external process invoked by the pipeline does not exit within the configured timeout
- **THEN** Steno terminates the process and records a failure, and later summarizations still run

### Requirement: External process failure text
A failure recorded for an external process SHALL carry the exit status and a fixed description.
The failure SHALL NOT carry the process's standard error output, because credential helpers can write secrets there and the failure text reaches the UI and the permanent log.

#### Scenario: Helper stderr stays out of the failure text
- **WHEN** a credential helper or kiro-cli exits nonzero and writes to standard error
- **THEN** the recorded failure names the exit status and what failed, and contains none of the standard error text

### Requirement: HTTP provider request timeout
HTTP provider requests SHALL allow at least one hour before timing out, since a long transcript can take Claude on Bedrock many minutes to summarize and the platform default of one minute fails a healthy request.

#### Scenario: A long inference is not cut off by the transport
- **WHEN** a provider takes longer than one minute but less than one hour to respond
- **THEN** the transport waits for the response rather than failing the request

### Requirement: Summarization triggers
Steno SHALL trigger summarization automatically the moment a capture session ends, if summarization is enabled and configured and the transcript meets a configured minimum length, and SHALL enforce a single-flight guard so at most one summarization runs at a time.
Steno SHALL offer a manual action to summarize a saved transcript on demand.

#### Scenario: Automatic summarization on session end
- **WHEN** a capture session ends and its transcript is saved, summarization is enabled and configured, and the transcript meets the minimum length
- **THEN** Steno summarizes that transcript without further user action

#### Scenario: Trivially short transcript skipped
- **WHEN** a saved transcript is shorter than the configured minimum length
- **THEN** Steno does not summarize it and records a skipped status

#### Scenario: Single-flight guard
- **WHEN** a summarization is already running and another session ends
- **THEN** Steno does not start a second concurrent summarization and processes the new transcript after the running one completes

#### Scenario: Manual summarization on demand
- **WHEN** the user invokes the manual summarize action for a saved transcript
- **THEN** Steno runs the summarization pipeline for that transcript regardless of the automatic setting

### Requirement: Summarize with the ending session's context
The automatic-on-end trigger SHALL summarize each finalized transcript with the context (title, platform, and start) of the session that produced it, even when another capture session begins in the same capture cycle, so a transcript is never summarized with a different meeting's context.

#### Scenario: Summarized with its own meeting's context on a switch
- **WHEN** one capture session ends and a different meeting's session begins in the same capture cycle
- **THEN** Steno summarizes the finalized transcript with the ending session's title, platform, and start, not the newly started session's

### Requirement: No duplicate queued summaries
The single-flight queue SHALL NOT enqueue a transcript that is already queued or currently running, so repeated triggers for the same transcript run the pipeline at most once.

#### Scenario: Duplicate enqueue runs once
- **WHEN** the same transcript is triggered for summarization again while it is already queued or running
- **THEN** Steno does not enqueue a second run for that transcript and the pipeline runs at most once for it

### Requirement: Launch-time summary backfill
Steno SHALL backfill saved transcripts that lack a summary at launch, only when summarization is in automatic mode.
Steno SHALL run that backfill at most once per launch, however often the main window reopens.

#### Scenario: Launch-time backfill
- **WHEN** Steno launches in automatic mode and finds saved transcripts that have no corresponding summary file
- **THEN** Steno summarizes those transcripts subject to the same enablement, configuration, and minimum-length rules

#### Scenario: Manual launch does not backfill
- **WHEN** Steno launches in manual or off mode with saved transcripts that have no summary file
- **THEN** Steno summarizes none of them and writes no log line for them

#### Scenario: Reopening the window does not backfill again
- **WHEN** the user closes the main window and reopens it from the menu bar during the same launch
- **THEN** Steno does not run backfill again and adds no log line for it

### Requirement: Summarization requests while off
When summarization is off, a summarization request SHALL NOT run the provider and SHALL record a visible skipped status "Summaries are off" and one skipped log line with that reason.

#### Scenario: A Summarize press while off says why
- **WHEN** summarization is off and a summarization request reaches the pipeline
- **THEN** Steno writes no note, shows the status "Summaries are off", and logs one skipped line with that reason

### Requirement: Summarization status in the UI
Steno SHALL show summarization status (idle, summarizing, done, or failed) for the most recent transcript without emitting a separate notification for every step.

#### Scenario: Status reflects a running summary
- **WHEN** summarization is running for the most recent transcript
- **THEN** the UI shows a summarizing status

#### Scenario: Status reflects the outcome
- **WHEN** summarization finishes or fails
- **THEN** the UI shows a done status with a way to reveal the summary file, or a failed status with a short reason

### Requirement: HTTP failures include the provider response detail
When a provider returns a non-success HTTP status, the summarization error SHALL
include the status code and a trimmed snippet of the response body, and SHALL NOT
include the request token.

#### Scenario: Non-success response carries the reason
- **WHEN** a provider returns a non-2xx response with an error body
- **THEN** the recorded failure includes the status code and a snippet of that body

#### Scenario: The token is never included in the error
- **WHEN** a provider request fails
- **THEN** the recorded failure message does not contain the request token

### Requirement: SigV4 request signing for Bedrock
Steno SHALL sign Amazon Bedrock runtime requests with AWS Signature Version 4 for the `bedrock` service, computing the signature over the canonical request, the string to sign, and the derived signing key, and SHALL attach the `Authorization`, `X-Amz-Date`, and payload hash headers, adding a session token header when temporary credentials are used.

#### Scenario: A Bedrock request carries a valid SigV4 authorization
- **WHEN** a Bedrock runtime request is prepared for signing
- **THEN** it carries an `Authorization` header beginning `AWS4-HMAC-SHA256` with the signed headers and signature, an `X-Amz-Date` header, and the payload SHA256 hash header

#### Scenario: Temporary credentials add a session token header
- **WHEN** the resolved AWS credentials include a session token
- **THEN** the signed request includes and signs the `x-amz-security-token` header

#### Scenario: Signing matches the AWS known-answer vectors
- **WHEN** signing a known reference request with a fixed key, date, region, and service
- **THEN** the derived signing key and the Authorization signature match the published AWS SigV4 known-answer vectors

### Requirement: AWS credential resolution at call time
AWS credentials SHALL be resolved at call time from environment variables, a static profile, or a profile `credential_process`, and SHALL NOT be persisted.

#### Scenario: Credentials are resolved fresh per call
- **WHEN** a Bedrock runtime summarization runs
- **THEN** AWS credentials are resolved from the environment or the configured profile at that time and no credential is written to settings

### Requirement: Self-healing settings migration for Bedrock SigV4
Loading summarization settings SHALL repair an older on-disk configuration that points a Claude model at a Bedrock endpoint through a non-SigV4 provider family, because neither the OpenAI path nor a Bedrock bearer token authenticates for Claude on Bedrock from this app.
The repair SHALL NOT require a manual step.

#### Scenario: Older Claude-on-Bedrock file self-heals on load
- **WHEN** a settings file has a non-SigV4 provider family, a Bedrock endpoint, and an Anthropic (Claude) model
- **THEN** loading it yields the Bedrock runtime SigV4 provider family, the `https://bedrock-runtime.<region>.amazonaws.com` endpoint, and the default AWS profile reference, with the model and other fields unchanged

#### Scenario: OpenAI model on Bedrock is left unchanged
- **WHEN** a settings file has the OpenAI-compatible family, a Bedrock endpoint, and an OpenAI-family model
- **THEN** loading it leaves the provider family, endpoint, and model unchanged

#### Scenario: Non-Bedrock endpoint is left unchanged
- **WHEN** a settings file targets a non-Bedrock endpoint
- **THEN** loading it leaves the provider family and endpoint unchanged

### Requirement: Bedrock SigV4 repair contents
The repair SHALL set the provider family to the Bedrock runtime SigV4 provider and set the endpoint to `https://bedrock-runtime.<region>.amazonaws.com`, preserving the region from the old host.
The repair SHALL point a non-profile key reference at the default AWS profile, leaving any other configuration untouched.

#### Scenario: An already-configured AWS profile is preserved
- **WHEN** a migrated settings file already carries an AWS profile key reference
- **THEN** loading it keeps that profile rather than overwriting it with the default

### Requirement: Local kiro-cli summarization provider
Steno SHALL provide a summarization provider that runs the local kiro-cli command-line tool in non-interactive mode with the shared summarization prompt, strips terminal control sequences from its output, extracts the JSON object, and decodes it into the meeting summary model.
No token or credential SHALL be included in any error message.

#### Scenario: Runs kiro-cli and decodes the summary
- **WHEN** the kiro-cli binary is present and returns model text containing the summary JSON
- **THEN** the provider returns the decoded meeting summary

#### Scenario: Terminal control sequences are stripped before decoding
- **WHEN** kiro-cli output wraps the JSON in ANSI escape sequences and carriage returns
- **THEN** the provider removes those sequences and still decodes the summary JSON

### Requirement: kiro-cli runs with Steno's own agent
The provider SHALL run kiro-cli with a Steno-owned agent that declares no tools, no auto-approved tools, no MCP servers, and one permission rule denying file reads everywhere.
Steno SHALL write the agent into its kiro-cli working directory before each run whenever its content differs.
The provider SHALL NOT rely on kiro-cli's default agent, so summaries work under both the v2 and v3 kiro-cli agent engines.

#### Scenario: kiro-cli runs with Steno's tool-less agent
- **WHEN** the provider runs kiro-cli
- **THEN** it passes `--agent` naming Steno's agent, and that agent's file in the working directory declares no tools, no auto-approved tools, no MCP servers, and only a rule denying file reads

#### Scenario: An edited agent file is restored
- **WHEN** the agent file in the working directory differs from Steno's definition
- **THEN** Steno rewrites it before running kiro-cli

### Requirement: kiro-cli agent file needs no upgrade
The agent file SHALL already be in the form kiro-cli's agent auto-upgrade accepts, so kiro-cli neither rewrites it nor leaves a backup copy beside it.

#### Scenario: kiro-cli leaves the agent file alone
- **WHEN** kiro-cli runs with Steno's agent file
- **THEN** the agent file is unchanged after the run and no backup copy of it appears beside it

### Requirement: kiro-cli binary resolution and errors
The provider SHALL resolve the kiro-cli binary from PATH and fall back to the standard toolbox location.
The provider SHALL report a not-configured error when the binary is absent, and SHALL report a no-access error that mentions kiro-cli login when kiro-cli exits nonzero.

#### Scenario: Missing binary reports not configured
- **WHEN** no kiro-cli binary can be found on PATH or at the toolbox location
- **THEN** the provider throws a not-configured error that names kiro-cli and writes no summary

#### Scenario: Nonzero exit reports no access
- **WHEN** kiro-cli exits nonzero, for example because the user is not signed in
- **THEN** the provider throws a no-access error that hints to run kiro-cli login and includes no token

### Requirement: kiro-cli summary timeout
Kiro CLI summary generation SHALL use a bounded 20-minute timeout, independently of the shorter shared timeout used by credential helpers, so observed valid long-running summaries can complete without allowing a hung process to run indefinitely.
A timeout error SHALL identify the elapsed timeout and suggest retrying, and SHALL NOT imply that the user must log in.

#### Scenario: Long-running kiro-cli summary completes within its provider deadline
- **WHEN** a valid Kiro CLI summarization takes longer than the shared three-minute helper timeout but less than 20 minutes
- **THEN** Steno allows it to complete instead of terminating it at three minutes

#### Scenario: Kiro CLI summary reaches its provider deadline
- **WHEN** Kiro CLI does not exit within 20 minutes
- **THEN** Steno terminates it and reports that summarization timed out and can be retried, without suggesting login

### Requirement: kiro-cli prompt on standard input
The provider SHALL pass the prompt to kiro-cli on standard input, not as a command-line argument, so a transcript larger than the operating system's argument size limit is still summarized and the transcript never appears in the process list.

#### Scenario: The prompt travels on standard input
- **WHEN** the provider runs kiro-cli
- **THEN** the summarization prompt is written to kiro-cli's standard input and no command-line argument contains the transcript

#### Scenario: A transcript over the argument limit is summarized
- **WHEN** the prompt is larger than the operating system's argument size limit (`ARG_MAX`, 1 MiB on macOS)
- **THEN** kiro-cli still starts and receives the whole prompt

### Requirement: kiro-cli launcher shim bypass
When the resolved file is a launcher script rather than the kiro-cli executable (the toolbox sandbox shim, which re-runs kiro-cli inside `aim sandbox` and injects a credentials MCP server into the agent file), the provider SHALL run the kiro-cli executable that launcher names instead, so Steno's agent reaches kiro-cli unmodified.

#### Scenario: The toolbox sandbox shim is bypassed
- **WHEN** the kiro-cli found on PATH is the toolbox launcher script that sets `KIRO_CLI_PATH` to its bundled executable and re-runs through `aim sandbox`
- **THEN** the provider runs that bundled executable directly, and the agent file is unchanged after the run

#### Scenario: A real kiro-cli executable is used as found
- **WHEN** the kiro-cli found on PATH is the kiro-cli executable itself
- **THEN** the provider runs it as found

### Requirement: Summarization attempt logging
Steno SHALL append one record per summarization attempt to a durable log at every terminal outcome of the pipeline (success, failure, skip, and not-configured), so a user can see whether and why any transcript was summarized.
Logging SHALL be best-effort and SHALL NOT block, delay, or fail summarization or capture under any error, and SHALL NOT record transcript content.

#### Scenario: A successful attempt is logged
- **WHEN** the pipeline summarizes a transcript successfully
- **THEN** one record with a success outcome and the written note file name is appended to the log

#### Scenario: A failed attempt is logged with a reason
- **WHEN** the provider fails
- **THEN** one record with a failure outcome and a short reason is appended to the log, and no summary file is written

#### Scenario: A skipped attempt is logged
- **WHEN** a transcript is below the configured minimum length
- **THEN** one record with a skipped outcome is appended to the log

#### Scenario: Logging never breaks the pipeline
- **WHEN** the log cannot be written
- **THEN** summarization and capture proceed unaffected

### Requirement: Summarization log record fields
Each log record SHALL include the time, the transcript file name, the provider family and model, the outcome, a short detail for failures and skips, the written note file name on success, and the elapsed time.

#### Scenario: A record carries its fields
- **WHEN** an attempt is logged
- **THEN** its record holds the time, the transcript file name, the provider family and model, the outcome, the elapsed time, a short detail for a failure or skip, and the note file name on success

### Requirement: Summarization log rotation
Before an append, a log at or over 1 MB (1,048,576 bytes) SHALL be renamed to `summarization.1.jsonl`, replacing an older copy, and a new log SHALL be started, so exactly one old copy is kept and no record is split between the two files.

#### Scenario: A full log rotates
- **WHEN** an attempt is logged while the log is at or over 1 MB
- **THEN** the log is renamed to `summarization.1.jsonl`, replacing any older copy, and the record starts a new log

### Requirement: Rich standalone note structure
The summarization prompt SHALL request a comprehensive, standalone meeting note intended to be understandable by a reader who was not present.
The prompt SHALL additionally request, only when the transcript supports them, strategic considerations, risks and open questions, announcements, and an appendix with meeting metadata and a short FAQ.

#### Scenario: Short meeting does not sprout empty sections
- **WHEN** a transcript supports only a subset of the requested sections
- **THEN** the produced note includes only the sections with content, without empty headings or filler

### Requirement: Core note sections
The requested structure SHALL include an executive summary, background and context, detailed discussion topics (each with what prompted the topic, the discussion, and its decisions or outcomes), a consolidated key-decisions rollup that records rationale and dependencies, and action items grouped by owner with a deadline (or an explicit TBD) and completion criteria.

#### Scenario: Prompt requests the rich structure
- **WHEN** Steno builds the summarization instruction for any provider
- **THEN** the instruction requests an executive summary, background and context, per-topic discussion with decisions or outcomes, a key-decisions rollup, and owner-grouped action items, and instructs the model to omit sections without content and to avoid inventing anything

### Requirement: Evidence-first prompt rules
The prompt SHALL retain the evidence-first rules: use only what the transcript supports, attribute points to the people who said them, preserve vivid statements as attributed verbatim quotes, scale depth to substance, omit sections with no content, and perform a final self-review for completeness and for action items that lack an owner or deadline.

#### Scenario: The prompt states the evidence rules
- **WHEN** Steno builds the summarization instruction for any provider
- **THEN** the instruction tells the model to use only what the transcript supports, attribute points to speakers, keep vivid statements as attributed verbatim quotes, scale depth to substance, omit empty sections, and self-review for completeness and for action items without an owner or deadline

### Requirement: Meeting header in the summarization request
Steno SHALL send the transcript to the provider after a meeting header with the meeting title, platform, and start date and time, one per line.
The instruction SHALL ask for the Appendix's meeting metadata from the meeting header or the transcript, so the model can report a duration it was given.

#### Scenario: The header precedes the transcript
- **WHEN** Steno summarizes a meeting
- **THEN** the request carries the meeting title, platform, and start date and time, one per line, before the transcript, and the instruction asks for the Appendix's meeting metadata from the header or the transcript

### Requirement: Duration line in the meeting header
When the meeting's duration is known and is at least one minute, the header SHALL also carry a `Duration:` line, formatted as the meeting list formats it (for example "45m" or "1h 05m").
When the duration is unknown or shorter than one minute, the header SHALL NOT carry a `Duration:` line.

#### Scenario: Known duration is sent
- **WHEN** Steno summarizes a meeting whose duration is known to be 65 minutes
- **THEN** the request's meeting header carries the line `Duration: 1h 05m` before the transcript

#### Scenario: Unknown duration is omitted
- **WHEN** Steno summarizes a meeting whose duration is unknown
- **THEN** the request's meeting header carries the title, platform, and date lines and no `Duration:` line

#### Scenario: Sub-minute duration is omitted
- **WHEN** Steno summarizes a meeting whose known duration is under one minute
- **THEN** the request's meeting header carries no `Duration:` line

### Requirement: Summaries answer from the transcript alone
The summarization instruction SHALL tell the model to answer from the meeting header and transcript alone, and not to call any tool or load any skill or resource, because kiro-cli offers every agent a resource loader and the user's installed skills, which add time and can change the note's format.

#### Scenario: The instruction forbids tools
- **WHEN** Steno builds the summarization instruction for any provider
- **THEN** the instruction says to call no tool and load no skill or resource, and to write the note from the header and transcript alone

### Requirement: Never summarize the meeting being recorded
The summarization pipeline SHALL NOT summarize the transcript of the meeting Steno is recording, whatever started the run (a list action, launch-time backfill, or a manual trigger), and SHALL record the attempt as skipped with the reason that the meeting is still being recorded, so no partial note is written for it.
The transcript SHALL be summarized normally once the session ends.

#### Scenario: Backfill during a meeting skips the live transcript
- **WHEN** launch-time backfill runs while a meeting is being recorded and that meeting's transcript has no note
- **THEN** Steno does not summarize it, writes no note for it, and logs it as skipped because it is still being recorded

#### Scenario: The live transcript is summarized after the meeting ends
- **WHEN** the recorded meeting's session ends and summarization runs for its transcript
- **THEN** Steno summarizes it like any saved transcript

### Requirement: Configured output limit and cut-off notes
The Anthropic Messages and Bedrock SigV4 providers SHALL send the configured maximum note length as `max_tokens`, and no fixed limit.
Both providers SHALL read the response's `stop_reason`.
A stop reason other than `max_tokens`, or a missing one, SHALL report a plain done status with no detail.

#### Scenario: The request carries the configured limit
- **WHEN** a summary runs through Anthropic (API key) or Amazon Bedrock (SigV4) with a maximum note length of N
- **THEN** the request body's `max_tokens` is N

#### Scenario: A complete note is not marked
- **WHEN** the provider response has any other stop reason, or none
- **THEN** the status is done with no limit and the log line has no detail

### Requirement: Cut-off note reporting
When the stop reason is `max_tokens`, Steno SHALL still write the note, SHALL report a done status that carries the limit the note stopped at, and SHALL log the attempt as done with the detail "Note was cut off at N tokens; raise Maximum note length in Settings".
The Notes list SHALL show that message once in a dismissible banner.

#### Scenario: A note that hit the limit is marked cut off
- **WHEN** the provider response has stop reason `max_tokens`
- **THEN** the note is written, the status is done with the limit, the log line carries the cut-off detail, and the Notes banner shows it

### Requirement: OpenRouter summarization provider
The system SHALL offer an OpenRouter provider that sends one non-streaming request to `POST <endpoint>/chat/completions`.
The request SHALL carry the model, a system message with the summary instruction, a user message with the transcript, and `max_tokens` set to the maximum note length.
The request MUST authenticate with `Authorization: Bearer <key>` and SHALL carry `X-Title: Steno`.

#### Scenario: Request shape
- **WHEN** a summarization runs with OpenRouter, model `openrouter/free`, and a stored key
- **THEN** the request goes to `https://openrouter.ai/api/v1/chat/completions` with a bearer key, `X-Title: Steno`, the model, a system and a user message, and `max_tokens`

### Requirement: OpenRouter response handling
The OpenRouter provider SHALL read the note from the first choice's message content.
It SHALL mark the note as cut off when that choice's `finish_reason` is `length`.
It SHALL fail with the message of an `error` object in the response.
A non-success HTTP status SHALL fail with the status and the provider's response detail.

#### Scenario: Cut-off note
- **WHEN** the response's first choice has `finish_reason` `length`
- **THEN** the summary is marked as cut off at the configured token limit

#### Scenario: Error in a success response
- **WHEN** the response carries an `error` object with a message and no choices
- **THEN** the summarization fails with that message

#### Scenario: Rate limited
- **WHEN** OpenRouter answers HTTP 429
- **THEN** the summarization fails and the status names HTTP 429 with OpenRouter's message
