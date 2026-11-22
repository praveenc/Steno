## Context

kiro-cli 3.5.0's `chat` takes the first question as an optional positional `[INPUT]`.
Its help mentions piped standard input only for engine selection, so standard input support was checked live on 2026-11-22: piping a one-line prompt into `kiro-cli chat --no-interactive --agent steno-summarizer --model claude-sonnet-4.6 --trust-tools=` from `~/.steno/.kiro-cwd`, with no positional input, exited 0 and printed the requested answer.
`SubprocessRunner.run` already drains stdout and stderr on separate queues under a watchdog.

## Goals / Non-Goals

**Goals:**

- A prompt of any size reaches kiro-cli.
- The transcript is not on any process's command line.

**Non-Goals:**

- Changing the prompt, the agent, the model flag, or the timeout.
- Sending input to `credential_process` helpers.

## Decisions

- **Standard input rather than a temporary file.**
  Alternative: write the prompt to a file and ask kiro-cli to read it; it lost because kiro-cli has no prompt-file flag, the agent has no tools to read a file, and a file would leave the transcript on disk after a crash.
- **Write the input on its own queue.**
  A child that writes output before it finishes reading would otherwise deadlock against a parent blocked on the write; stdout and stderr are already drained concurrently, and this keeps all three pipes independent.
- **Set `F_SETNOSIGPIPE` on the write end and ignore write errors.**
  A child that exits without reading would make a plain write raise `SIGPIPE` and kill Steno.
  With the flag the write fails with `EPIPE`, the writer stops, and the child's exit status alone decides the outcome.
  Alternative: ignore `SIGPIPE` process-wide; it lost because it changes behavior for all of Steno to fix one pipe.
- **Pass standard input as a third closure parameter.**
  The runner is injected so tests can assert what kiro-cli receives; making the input a parameter lets a test assert that the prompt is in the input and absent from the arguments.

## Risks / Trade-offs

- [A future kiro-cli stops reading standard input when `--no-interactive` is set] → The summary would fail on every run, visibly, through the existing nonzero-exit and decode errors; the opt-in `KiroCLIProviderLiveTests` exercises the real binary.
- [The live check used a short prompt] → The unit test sends 2 MB through `SubprocessRunner` to `/bin/cat` and reads it back, so the size path is covered without kiro-cli.
