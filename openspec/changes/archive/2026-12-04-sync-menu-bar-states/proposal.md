## Why

The app-shell menu bar requirement lists four icon states: needs permission, not watching, watching, and recording.
`warn-when-captions-off` (2026-12-04) added a fifth, `CapturePillState.noCaptions`, which the menu bar icon shows through `menuBarSymbol` and the panel shows as its status card.
The meeting-capture spec already names that state for the toolbar capsule, but the app-shell spec does not name it for the menu bar.

## What Changes

- The Menu bar status item requirement names the No captions state among the icon states.
- A new scenario: a meeting live for 15 seconds with no caption line shows the `captions.bubble` symbol in the menu bar, and the panel reads No captions over "Turn on captions in <platform>".
- No code change: the spec is brought in line with what the code already does.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `app-shell`: Menu bar status item (adds the No captions state and a scenario).

## Impact

- `openspec/specs/app-shell/spec.md` only.
