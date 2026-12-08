# Design: OpenRouter provider

## Decisions

### A new provider family, not the OpenAI-compatible one
OpenRouter gets its own `ProviderFamily.openRouter`.
The existing `openAICompatible` family speaks the Responses API, has no live model list, and stays hidden from the picker.
OpenRouter's stable surface is Chat Completions, it lists models publicly, and it needs a free filter, so sharing the family would mean branching on the host everywhere.
Alternative considered: point `openAICompatible` at OpenRouter's Responses endpoint; rejected because that endpoint is in beta and the hidden family's behavior would change for existing files.

### Free models are identified by id
A model is free when its id ends in `:free` or is `openrouter/free`, as local-llm-ui does.
Alternative considered: `pricing.prompt == "0"`; rejected because some zero-priced entries are not chat models.

### Free filter is a persisted setting
`openRouterFreeOnly` lives in the settings file, off by default, so the choice survives restarts.
The configured model is always listed even when it is not free, so turning the filter on never hides what is in use.

### Default model `openrouter/free`
A fresh OpenRouter selection uses the free router, so a new key works at once and never bills.
The user can pick any listed or custom model.

### One Keychain item per key provider
Anthropic keeps the existing `provider-key` account, so saved keys keep working.
OpenRouter uses `openrouter-key`.
Without the environment fallback a key reference would point at nothing; OpenRouter falls back to `OPENROUTER_API_KEY`.

### Request shape
Non-streaming `chat/completions` with `model`, a system and a user message, and `max_tokens` from Maximum note length.
Steno sends `X-Title: Steno` and `HTTP-Referer` with the project URL, which OpenRouter uses for app attribution only.
A `finish_reason` of `length` marks the note as cut off, like the other providers.
An error object in a 200 response is reported as a no-access error with its message.

### Notes step shows the resolved folder
`notesDestinationDescription` returns the resolved notes folder (tilde-abbreviated) when no vault is set, built from the same resolver summarization writes with.
The setup step shows "Using Steno's folder" with a checkmark in place of the disabled button.
