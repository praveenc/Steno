## Context

- Both settings models load their file in `init` and call `persist()` only from a property setter, so a value changed by decoding (migration, clamping, normalization) lived in memory only.
- On 2026-12-04 the installed build showed 15 seconds in Settings and used 15 while the file said 30; it was rewritten at 09:53:50 only because a Settings click changed the wait.

## Goals / Non-Goals

**Goals:**

- After launch, each settings file decodes to exactly what the app shows and uses.

**Non-Goals:**

- A Save button, a confirmation, or a "Saved" indicator: Mac settings apply on change.
- Onboarding state, which has no migration.

## Decisions

### Write back when the bytes differ

On load, each model compares the file's bytes with the encoding of the loaded settings and saves when they differ.
Comparing bytes rather than values also brings an older file's layout (no `version` key, unsorted keys) up to date, once.
Alternative: save on every launch.
Rejected: it rewrites an unchanged file each launch and changes its modification time for nothing.
Alternative: compare decoded values.
Rejected: an old file whose values happen to match but lacks `version` would then be migrated again on every launch.

### A damaged summarization file is kept

Loading a summarization file that does not decode yields summarization off and leaves the file for inspection (an existing rule); writing back would replace that evidence with defaults, so the write-back requires a file that decodes.

## Risks / Trade-offs

- [A rewrite at launch races a user editing the file by hand] → Same as any setting change today; the file is written atomically.
