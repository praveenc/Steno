## MODIFIED Requirements

### Requirement: Local kiro-cli summarization provider
Steno SHALL provide a summarization provider that runs the local kiro-cli command-line tool in non-interactive mode with the shared summarization prompt, strips terminal control sequences from its output, extracts the JSON object, and decodes it into the meeting summary model.
The provider SHALL run kiro-cli with a Steno-owned agent that declares no tools, no auto-approved tools, no MCP servers, and one permission rule denying file reads everywhere, written into Steno's kiro-cli working directory before each run whenever its content differs, and SHALL NOT rely on kiro-cli's default agent, so summaries work under both the v2 and v3 kiro-cli agent engines.
The agent file SHALL already be in the form kiro-cli's agent auto-upgrade accepts, so kiro-cli neither rewrites it nor leaves a backup copy beside it.
The provider SHALL resolve the kiro-cli binary from PATH and fall back to the standard toolbox location, SHALL report a not-configured error when the binary is absent, and SHALL report a no-access error that mentions kiro-cli login when kiro-cli exits nonzero.
When the resolved file is a launcher script rather than the kiro-cli executable (the toolbox sandbox shim, which re-runs kiro-cli inside `aim sandbox` and injects a credentials MCP server into the agent file), the provider SHALL run the kiro-cli executable that launcher names instead, so Steno's agent reaches kiro-cli unmodified.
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
- **THEN** it passes `--agent` naming Steno's agent, and that agent's file in the working directory declares no tools, no auto-approved tools, no MCP servers, and only a rule denying file reads

#### Scenario: An edited agent file is restored
- **WHEN** the agent file in the working directory differs from Steno's definition
- **THEN** Steno rewrites it before running kiro-cli

#### Scenario: The prompt travels on standard input
- **WHEN** the provider runs kiro-cli
- **THEN** the summarization prompt is written to kiro-cli's standard input and no command-line argument contains the transcript

#### Scenario: A transcript over the argument limit is summarized
- **WHEN** the prompt is larger than the operating system's argument size limit (`ARG_MAX`, 1 MiB on macOS)
- **THEN** kiro-cli still starts and receives the whole prompt

#### Scenario: The toolbox sandbox shim is bypassed
- **WHEN** the kiro-cli found on PATH is the toolbox launcher script that sets `KIRO_CLI_PATH` to its bundled executable and re-runs through `aim sandbox`
- **THEN** the provider runs that bundled executable directly, and the agent file is unchanged after the run

#### Scenario: A real kiro-cli executable is used as found
- **WHEN** the kiro-cli found on PATH is the kiro-cli executable itself
- **THEN** the provider runs it as found

## ADDED Requirements

### Requirement: Summaries answer from the transcript alone
The summarization instruction SHALL tell the model to answer from the meeting header and transcript alone, and not to call any tool or load any skill or resource, because kiro-cli offers every agent a resource loader and the user's installed skills, which add time and can change the note's format.

#### Scenario: The instruction forbids tools
- **WHEN** Steno builds the summarization instruction for any provider
- **THEN** the instruction says to call no tool and load no skill or resource, and to write the note from the header and transcript alone
