## Context

- `Sources/StenoCore/Surfaces/CaptureStatusPill.swift`: `CapturePillState` has five cases, `needsPermission`, `notWatching`, `watching`, `recording`, and `noCaptions`.
- `openspec/specs/app-shell/spec.md`, scenario "Capture state changes", names four of them.

## Goals / Non-Goals

**Goals:**

- The spec names every state the shell presents.

**Non-Goals:**

- Any change to shell behavior, including when the menu bar shows Stop Recording.

## Decisions

### Edit the scenario, not the requirement text

The requirement text speaks of one shared capture state without listing cases, so only the scenario's list needs the fifth state.
Alternative: add a separate scenario for no-captions.
Rejected: the existing scenario already describes the behavior; a second would repeat it.

## Risks / Trade-offs

- [A future state is added without a spec update] → The menu bar tests list one sample per case, so a reviewer adding a case sees the list to extend.
