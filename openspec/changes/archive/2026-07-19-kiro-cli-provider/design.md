# Design: local kiro-cli summarization provider

## Context
Steno already abstracts summarization behind `SummarizationProvider` and selects a concrete provider by configuration in `SummarizationCoordinator.defaultProviderFactory`. The coordinator's pipeline requires `KeyResolver.resolve(keyReference)` to return a non-nil value before it runs, which is how the SigV4 path passes without a bearer token (its `.awsProfile` reference resolves to the profile name as a sentinel). The subprocess machinery to run a local tool, drain stderr on a separate queue, and surface a nonzero exit already exists in `AWSCredentialResolver.runProcessDefault`.

## Goals
- Add kiro-cli as a selectable provider that stores no secret.
- Reuse the shared prompt (`SummaryPrompt`) and decoder (`SummaryDecoding`) so the JSON contract is identical across providers.
- Keep Amazon Bedrock (SigV4) the default; leave every existing configuration untouched.

## Decisions

### A non-secret key reference sentinel
Add `KeyReference.kiroCLI`. `KeyResolver` resolves it to a fixed non-empty sentinel (`"kiro-cli"`) so the coordinator's key guard passes even when the app is launched from Finder with a minimal environment. The provider ignores the token entirely; kiro-cli owns auth.

### The provider shells out, matching NoteBuddy
`KiroCLIProvider` runs `kiro-cli chat --no-interactive --model <alias> --trust-all-tools "<prompt>"`. Unlike NoteBuddy it does not pass `--agent` or `--require-mcp-startup`, because Steno has no MCP surface; the default agent is sufficient for a plain summarization prompt, and `--trust-all-tools` avoids an interactive trust prompt that would hang under `--no-interactive`. The prompt is the shared instruction plus user content, passed as a single positional argument (the same shape NoteBuddy uses).

### Output cleaning and decoding
kiro-cli prints terminal control sequences even in non-interactive mode. The provider strips ANSI CSI sequences and carriage returns (`\u{1B}\[[0-9;]*[a-zA-Z]|\r`), then hands the text to the existing `SummaryDecoding.decodeSummary`, which extracts the outermost brace-delimited object before decoding. This tolerates stray prose around the JSON.

### Binary resolution and errors
The binary is resolved from `PATH` first, then the standard toolbox location (`~/.toolbox/bin/kiro-cli`), else the bare name. Because a Finder-launched macOS app inherits only a minimal `PATH`, the toolbox fallback matters. Errors are explicit: a missing binary is `notConfigured` ("kiro-cli was not found"), and a nonzero exit is `noAccess` with a trimmed stderr snippet and a hint to run `kiro-cli login`. The token is never included in any error.

### Subprocess safety
The provider carries an injectable `runProcess` closure (default mirrors `AWSCredentialResolver`: run off the main thread inside a continuation, drain stderr on its own queue to avoid a pipe deadlock, treat a nonzero exit as an error). Tests inject a fake closure, so the real subprocess never runs under test.

### Normalization guard
`SummarizationSettings.normalized()` rewrites a Bedrock-host Anthropic model on a non-SigV4 family back to SigV4. A kiro-cli configuration must never be rewritten, so `normalized()` returns early for the `kiroCLI` family. The kiro-cli model field carries a kiro-cli alias (default `claude-sonnet-4.6`), not a Bedrock model id, and its endpoint is unused.

### Settings selection scope
Settings gains a two-option provider picker: Amazon Bedrock (SigV4) and Kiro CLI (local login), with Bedrock the default. This is the smallest control that delivers the ask; the full multi-provider editor (OpenAI, Anthropic, custom endpoints) stays deferred to onboarding-setup. Selecting a provider sets the family, model, endpoint, and key reference together and persists them. Selecting kiro-cli requires no key entry.

## Alternatives considered
- Extracting a shared subprocess runner used by both the credential resolver and this provider. Rejected for now to avoid destabilizing the shipped, user-confirmed SigV4 path; the small duplication is contained and the provider is independently testable.
- Passing the prompt on stdin instead of as an argument. Rejected to match NoteBuddy's proven invocation; transcripts are well within the macOS argument-size limit.
