# Tasks

## 1. Provider
- [x] 1.1 Add `ProviderFamily.openRouter` (selectable, uses a key, sends max tokens, display names)
- [x] 1.2 Add `OpenRouterProvider` over `chat/completions`, with cut-off detection and error extraction
- [x] 1.3 Wire it in the provider factory and the provider selection (endpoint, default model, key reference)
- [x] 1.4 Store keys per provider (`provider-key` for Anthropic, `openrouter-key` for OpenRouter)

## 2. Models
- [x] 2.1 Live OpenRouter model listing from `GET /models` with a built-in fallback
- [x] 2.2 Persisted `openRouterFreeOnly` filter and its Settings toggle

## 3. Notes step
- [x] 3.1 Show the resolved default notes folder and mark Steno's folder as chosen

## 4. Ship
- [x] 4.1 Unit tests for the provider, listing, free filter, key storage, and notes description
- [x] 4.2 Build and test through `Scripts/swift.sh`
- [x] 4.3 VERSION 0.2.0, CHANGELOG, README provider list
