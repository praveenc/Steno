# Tasks

## 1. Defaults
- [x] 1.1 Set the default provider family to Anthropic Messages
- [x] 1.2 Set the default endpoint base to `.../anthropic/v1`

## 2. Migration
- [x] 2.1 Add `SummarizationSettings.normalized()` that rewrites only the
      Mantle + Anthropic model + OpenAI-compatible combination
- [x] 2.2 Apply `normalized()` in `load(from:)` after decode

## 3. Tests
- [x] 3.1 Defaults assert Anthropic Messages family and `/anthropic/v1`
- [x] 3.2 `normalized()` rewrites the broken combination
- [x] 3.3 `normalized()` leaves an OpenAI gpt-oss Mantle config unchanged
- [x] 3.4 `normalized()` leaves a non-Mantle Claude endpoint unchanged
- [x] 3.5 `load()` self-heals an older on-disk file

## 4. Gate
- [x] 4.1 swift build and swift test pass
- [x] 4.2 No em or en dashes in changed files
