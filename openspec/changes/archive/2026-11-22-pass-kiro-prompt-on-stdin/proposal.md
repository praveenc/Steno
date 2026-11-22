## Why

`KiroCLIProvider.summarize` passes the whole prompt, instruction plus transcript, as one command-line argument.
macOS limits a new process's arguments and environment together to `ARG_MAX`, 1 MiB.
Measured on this Mac: an 1,100,000 byte argument fails with `E2BIG` ("Argument list too long"), so kiro-cli never starts and the summary fails for a long meeting.
The largest transcript today is 372 KB, and a full day's call can pass the limit.
The argument is also visible to every local process through `ps`, which exposes the transcript.

## What Changes

- `SubprocessRunner.run` takes optional `input` bytes and writes them to the child's standard input.
- The kiro-cli provider writes the prompt to standard input and no longer puts it on the command line.
- The kiro-cli process runner closure takes the standard input as a third parameter; the model list call passes none.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `transcript-summarization`: "Local kiro-cli summarization provider" requires the prompt on standard input.

## Impact

- `Sources/StenoCore/Summarize/SubprocessRunner.swift`: stdin support.
- `Sources/StenoCore/Summarize/KiroCLIProvider.swift` and `ModelCatalog.swift`: the runner closure's type and the summarize arguments.
- Tests that fake the kiro-cli runner take the extra parameter.
- `AWSCredentialResolver` is unchanged; it passes no input.
