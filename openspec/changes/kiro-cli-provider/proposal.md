# Add a local kiro-cli summarization provider

## Why
Summarization today needs either a bearer token (OpenAI or Anthropic) or resolvable AWS credentials for the Bedrock SigV4 default. Both require the user to manage a secret or an AWS sign-in. NoteBuddy sidesteps this by delegating to the local `kiro-cli` tool, which owns its own login (Builder ID or internal), so the app stores no credential at all.

Praveen asked for the same option in Steno: keep Amazon Bedrock (SigV4) as the default, and add a local kiro-cli provider the user can pick when they would rather lean on their existing kiro-cli login than manage AWS credentials.

## What Changes
- Add a `kiroCLI` provider family and a matching non-secret key reference sentinel, so the coordinator's key guard passes without storing anything.
- Add a `KiroCLIProvider` that builds the shared summarization prompt, runs `kiro-cli chat --no-interactive --model <alias> --trust-all-tools "<prompt>"` off the main thread, strips terminal control sequences from stdout, extracts the JSON object, and decodes it into the existing `MeetingSummary`. It reports a clear not-configured error when kiro-cli is absent and a no-access error (mentioning `kiro-cli login`) on a nonzero exit.
- Wire the new family into the coordinator's provider factory and the key resolver.
- Add a provider selector to Settings so the user can choose Amazon Bedrock (default) or the local kiro-cli login. The kiro-cli option needs no key entry.
- Keep the Bedrock SigV4 provider as the default; no existing configuration changes behavior.

## Impact
- Affected specs: `transcript-summarization` (provider families, authentication, and a new provider requirement), `summarization-settings` (provider selection and the active key source and provider name display).
- Affected code: `SummarizationTypes.swift`, `KeyResolver.swift`, `SummarizationCoordinator.swift`, `SummarizationSettings.swift`, `SummarizationSettingsModel.swift`, `SettingsView.swift`, and a new `KiroCLIProvider.swift`.
- No new package dependency. The subprocess pattern reuses the one already proven by the AWS credential resolver.
