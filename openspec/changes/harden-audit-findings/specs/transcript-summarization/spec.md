## MODIFIED Requirements

### Requirement: Provider authentication and key handling
Steno SHALL authenticate to a provider either with a bearer token (read from the environment or the macOS Keychain) for the OpenAI-compatible and Anthropic Messages providers, or with AWS SigV4 request signing for the Bedrock runtime provider, using AWS credentials resolved at call time from the environment or a named AWS profile. The Bedrock runtime provider SHALL take its profile name from the persisted AWS profile setting and SHALL NOT consult the bearer-key resolution path, so a key stored for another provider can never be used as, or echoed as, a profile name. For the local kiro-cli provider, Steno SHALL delegate authentication entirely to kiro-cli's own login and SHALL store no credential of any kind for it. Steno SHALL NOT persist any secret or long-lived credential in the plaintext settings file: the settings SHALL store only a reference (an environment variable name, a Keychain location, an AWS profile name, or a non-secret kiro-cli sentinel), never the secret.

#### Scenario: Bearer token supplied from the environment
- **WHEN** the configured key reference points to an environment variable that holds a bearer token
- **THEN** the provider sends the request with that token as a bearer credential and no token is written to settings

#### Scenario: Bedrock runtime authenticates with SigV4 from an AWS profile
- **WHEN** the key reference is an AWS profile and credentials resolve for it
- **THEN** the Bedrock runtime request is signed with SigV4 and no secret is written to settings

#### Scenario: A stored key does not leak into the Bedrock profile
- **WHEN** the Bedrock runtime provider is selected while a key is stored in the Keychain and the key reference still points at it
- **THEN** the provider resolves credentials for the persisted AWS profile name, and the stored key value appears in no request, status message, or log entry

#### Scenario: No usable credentials present
- **WHEN** summarization is enabled but no AWS credentials can be resolved for the configured profile
- **THEN** the pipeline records a failure status that names the missing credentials and writes no summary file

#### Scenario: kiro-cli provider stores no credential
- **WHEN** the kiro-cli provider is selected
- **THEN** the settings file records only a non-secret sentinel reference and Steno relies on kiro-cli's existing login, writing no token or credential

### Requirement: Summarization configuration and defaults
Steno SHALL persist summarization settings (enablement, provider family, endpoint base URL, model, reasoning effort, key reference, automatic-on-end, minimum transcript length, and the summaries directory) with safe defaults, so that summarization can run before a dedicated settings UI exists. The defaults SHALL be the Amazon Bedrock runtime endpoint in us-west-2 (`https://bedrock-runtime.us-west-2.amazonaws.com`) with the Bedrock runtime SigV4 provider family, model `global.anthropic.claude-opus-4-6` at high reasoning effort, and an AWS profile key reference. A settings file that is absent SHALL yield the defaults. A settings file that exists but cannot be read or decoded SHALL yield the defaults with summarization disabled, so a damaged file can never re-enable automatic transmission that the user had turned off.

#### Scenario: Defaults apply on first use
- **WHEN** no summarization settings file exists
- **THEN** Steno uses the built-in defaults (Bedrock runtime SigV4 provider, us-west-2, `https://bedrock-runtime.us-west-2.amazonaws.com`, `global.anthropic.claude-opus-4-6`, high reasoning effort, AWS profile reference) and does not fail

#### Scenario: A damaged settings file fails closed
- **WHEN** the settings file exists but is not valid JSON for the settings shape
- **THEN** Steno loads the defaults with summarization disabled, calls no provider, and does not overwrite the damaged file

#### Scenario: Disabled by configuration
- **WHEN** summarization is disabled in settings
- **THEN** the pipeline does not call any provider and writes no summary file

### Requirement: Best-effort summarization pipeline
Steno SHALL run summarization as a best-effort pipeline that reads a transcript, calls the provider, renders Markdown, and writes one summary file, and that SHALL NOT block, delay, or fail the capture of transcripts under any error. When the pipeline invokes an external process (a local CLI provider or a credential helper), it SHALL bound that process with a timeout and SHALL terminate a process that exceeds it, recording a failure, so a hung external process cannot stall summarization indefinitely. A failure recorded for an external process SHALL carry the exit status and a fixed description, and SHALL NOT carry the process's standard error output, because credential helpers can write secrets there and the failure text reaches the UI and the permanent log. HTTP provider requests SHALL allow at least one hour before timing out, since a long transcript can take Claude on Bedrock many minutes to summarize and the platform default of one minute fails a healthy request.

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

#### Scenario: Helper stderr stays out of the failure text
- **WHEN** a credential helper or kiro-cli exits nonzero and writes to standard error
- **THEN** the recorded failure names the exit status and what failed, and contains none of the standard error text

#### Scenario: A long inference is not cut off by the transport
- **WHEN** a provider takes longer than one minute but less than one hour to respond
- **THEN** the transport waits for the response rather than failing the request
