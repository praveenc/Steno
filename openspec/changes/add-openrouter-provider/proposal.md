# Add OpenRouter as a summarization provider

## Why

Steno summarizes with Amazon Bedrock, Anthropic, or kiro-cli, and each needs a paid account or a company login.
OpenRouter reaches hundreds of models with one API key, and some of them cost nothing (ids ending in `:free`, and the `openrouter/free` router).
Offering it, with a way to see only the free models, lets a new user summarize meetings without paying.

The first-run notes step also confuses new users: with no vault chosen it says "Steno's folder" without a path, and its "Keep in Steno's folder" button is greyed out because that choice is already active, so it reads as "no default, and the button does not work".

## What Changes

- Add an OpenRouter provider family that calls `POST https://openrouter.ai/api/v1/chat/completions` with a bearer key.
- List OpenRouter's models live from `GET /models`, with a built-in fallback, and offer a persisted "Free models only" filter.
- Default a fresh OpenRouter selection to `openrouter/free`, which never bills.
- Store each API-key provider's key in its own Keychain item, so an Anthropic key and an OpenRouter key no longer overwrite each other.
- The notes step shows the real default folder path and marks Steno's folder as the current choice instead of a disabled button.
- Release as 0.2.0.

## Impact

- Specs: `transcript-summarization`, `summarization-settings`, `onboarding-setup`.
- Code: `Sources/StenoCore/Summarize/` (new `OpenRouterProvider`, `ModelCatalog`, settings and settings model), `Sources/StenoCore/Surfaces/` (Settings and setup views).
- Settings file gains `openRouterFreeOnly`; older files load with it off.
