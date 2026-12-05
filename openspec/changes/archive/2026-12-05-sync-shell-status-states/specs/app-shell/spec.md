## MODIFIED Requirements

### Requirement: Consistent shell status presentation
The toolbar status capsule, its detail popover, and the menu bar panel and icon SHALL use the same capture-state vocabulary, icon treatment, typography hierarchy, and semantic colors.
The presentations SHALL continue to derive behavior from the existing shared capture state and SHALL NOT add a manual start control.
Every presentation SHALL read one shared derived capture state rather than deriving its own, so no two visible presentations can disagree about the current state.

#### Scenario: Capture state changes
- **WHEN** capture changes among permission-needed, not-watching, watching, recording, and no-captions
- **THEN** every visible shell presentation updates to the corresponding shared label, icon, and semantic state without presenting contradictory status

#### Scenario: Menu bar panel opens
- **WHEN** the user opens Steno from the menu bar
- **THEN** the panel separates current status from quick actions using the same visual language as the main window while preserving every existing action

#### Scenario: Multiple presentations are visible at once
- **WHEN** the capture state changes while both the toolbar capsule and the menu bar icon are visible
- **THEN** both reflect the same state, because both read the one derived state rather than computing it separately
