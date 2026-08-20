## ADDED Requirements

### Requirement: Branded setup hierarchy and progress
The setup sheet SHALL retain its existing five-step sequence while presenting the Steno mark, the current step title, and visible progress through the sequence.
The content area and footer controls SHALL remain positionally stable as the step changes.

#### Scenario: Setup step is shown
- **WHEN** any setup step appears
- **THEN** the sheet identifies Steno, names the current step, indicates progress through all five steps, and keeps navigation controls in a consistent location

### Requirement: Accessible setup transitions and states
Setup MAY use a short opacity and horizontal movement transition between steps when Reduce Motion is disabled.
When Reduce Motion is enabled, the step SHALL change without spatial movement.
Permission, configured, warning, and completion states SHALL use both an icon and a text label.

#### Scenario: User advances with standard motion
- **WHEN** Reduce Motion is disabled and the user advances or returns between setup steps
- **THEN** the content changes with a short non-bouncing transition while the sheet frame and footer remain stable

#### Scenario: User advances with reduced motion
- **WHEN** Reduce Motion is enabled and the user advances or returns between setup steps
- **THEN** the content changes without horizontal movement or continuous decorative animation

#### Scenario: Setup state is communicated
- **WHEN** setup shows missing or granted permission, provider configuration, notes destination, or completion
- **THEN** the state is understandable from its text and icon without depending only on color
