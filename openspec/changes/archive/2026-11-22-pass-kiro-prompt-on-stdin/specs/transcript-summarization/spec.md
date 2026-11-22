## MODIFIED Requirements

### Requirement: Local kiro-cli summarization provider
Steno SHALL provide a summarization provider that runs the local kiro-cli command-line tool in non-interactive mode with the shared summarization prompt, strips terminal control sequences from its output, extracts the JSON object, and decodes it into the meeting summary model.
The provider SHALL run kiro-cli with a Steno-owned agent that declares no tools, no auto-approved tools, no permission rules, and no MCP servers, written into Steno's kiro-cli working directory before each run whenever its content differs, and SHALL NOT rely on kiro-cli's default agent, so summaries work under both the v2 and v3 kiro-cli agent engines.
The provider SHALL resolve the kiro-cli binary from PATH and fall back to the standard toolbox location, SHALL report a not-configured error when the binary is absent, and SHALL report a no-access error that mentions kiro-cli login when kiro-cli exits nonzero.
Kiro CLI summary generation SHALL use a bounded 20-minute timeout, independently of the shorter shared timeout used by credential helpers, so observed valid long-running summaries can complete without allowing a hung process to run indefinitely.
A timeout error SHALL identify the elapsed timeout and suggest retrying, and SHALL NOT imply that the user must log in.
The provider SHALL pass the prompt to kiro-cli on standard input, not as a command-line argument, so a transcript larger than the operating system's argument size limit is still summarized and the transcript never appears in the process list.
No token or credential SHALL be included in any error message.

#### Scenario: Runs kiro-cli and decodes the summary
- **WHEN** the kiro-cli binary is present and returns model text containing the summary JSON
- **THEN** the provider returns the decoded meeting summary

#### Scenario: Long-running kiro-cli summary completes within its provider deadline
- **WHEN** a valid Kiro CLI summarization takes longer than the shared three-minute helper timeout but less than 20 minutes
- **THEN** Steno allows it to complete instead of terminating it at three minutes

#### Scenario: Kiro CLI summary reaches its provider deadline
- **WHEN** Kiro CLI does not exit within 20 minutes
- **THEN** Steno terminates it and reports that summarization timed out and can be retried, without suggesting login

#### Scenario: Missing binary reports not configured
- **WHEN** no kiro-cli binary can be found on PATH or at the toolbox location
- **THEN** the provider throws a not-configured error that names kiro-cli and writes no summary

#### Scenario: Nonzero exit reports no access
- **WHEN** kiro-cli exits nonzero, for example because the user is not signed in
- **THEN** the provider throws a no-access error that hints to run kiro-cli login and includes no token

#### Scenario: Terminal control sequences are stripped before decoding
- **WHEN** kiro-cli output wraps the JSON in ANSI escape sequences and carriage returns
- **THEN** the provider removes those sequences and still decodes the summary JSON

#### Scenario: kiro-cli runs with Steno's tool-less agent
- **WHEN** the provider runs kiro-cli
- **THEN** it passes `--agent` naming Steno's agent, and that agent's file in the working directory declares no tools, no auto-approved tools, no permission rules, and no MCP servers

#### Scenario: An edited agent file is restored
- **WHEN** the agent file in the working directory differs from Steno's definition
- **THEN** Steno rewrites it before running kiro-cli

#### Scenario: The prompt travels on standard input
- **WHEN** the provider runs kiro-cli
- **THEN** the summarization prompt is written to kiro-cli's standard input and no command-line argument contains the transcript

#### Scenario: A transcript over the argument limit is summarized
- **WHEN** the prompt is larger than the operating system's argument size limit (`ARG_MAX`, 1 MiB on macOS)
- **THEN** kiro-cli still starts and receives the whole prompt
