## Context

`CapturePillState` in `Sources/StenoCore/Surfaces/CaptureStatusPill.swift` has five cases.
`menuBarSymbol` returns `systemImage`, which is `captions.bubble` for `noCaptions`.
`AppModel.menuBarSymbol` forwards it to the `MenuBarExtra` label in `StenoApp.swift`.
`MenuBarView` draws the same state through `StatusGlyph` and `CaptureStatusFace`: the label `No captions` over the caption `Turn on captions in <platform>`, tinted orange.
`CaptureEngine.checkCaptions` sets the state after `noCaptionsAfter` (15 seconds) with no caption line, and clears it when a line arrives.

## Goals / Non-Goals

**Goals:**

- The app-shell spec names every state the menu bar icon can show, with the symbol and wording the code uses.

**Non-Goals:**

- Any behavior change.
- The Stop Recording action in the No captions state: `MenuBarView` offers it only in the recording state, and changing that is a behavior question for a separate change.
- The Consistent shell status presentation requirement, whose scenario also lists four states; this change touches only the menu bar requirement.

## Decisions

- Name the state by its label, No captions, as the meeting-capture spec does for the capsule, and give the SF Symbol name in the scenario so a reader can check it against `systemImage`.
- Keep the 15 second threshold in the scenario, matching `CaptureEngine.noCaptionsAfter` and the meeting-capture requirement.

## Risks / Trade-offs

- [The symbol name ties the spec to one SF Symbol] -> It is already pinned by `systemImage`; a later symbol change updates both.
