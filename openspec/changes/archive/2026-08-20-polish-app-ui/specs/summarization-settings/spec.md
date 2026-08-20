## ADDED Requirements

### Requirement: Readable Settings composition
Each Settings category SHALL retain its existing controls while presenting a clear page hierarchy, consistent section rhythm, and a readable maximum content width at large window sizes.
Settings SHALL present General, AI Provider, and Advanced in a compact category rail rather than a top tab strip, with the selected category shown in one focused content column.
When Settings is active, this category rail SHALL replace the normal app-navigation sidebar and provide a Back to Notes action so the window does not contain nested navigation rails.
Labels, values, helper text, and related actions SHALL remain aligned and visually grouped.

#### Scenario: Settings opens in a wide window
- **WHEN** the user opens any Settings category in a wide main window
- **THEN** the form remains at a readable width and its sections do not stretch controls and helper text across the entire detail pane

#### Scenario: Settings opens at minimum size
- **WHEN** the main window is at its supported minimum size
- **THEN** the category rail and every existing setting remain readable and operable without overlapping labels, fields, or buttons

#### Scenario: User changes Settings category
- **WHEN** the user selects General, AI Provider, or Advanced from the category rail
- **THEN** the selected category is clearly indicated and its existing controls replace the content column without opening another window

#### Scenario: User leaves Settings
- **WHEN** the user chooses Back to Notes from the Settings category rail
- **THEN** Notes becomes the selected surface and the normal app-navigation sidebar returns

### Requirement: Settings value and action hierarchy
Model identifiers, endpoint values, and profile details SHALL use a technical text treatment that distinguishes them from prose.
Primary, secondary, reset, and destructive actions SHALL use consistent native button emphasis, and removing a stored key SHALL be visually identifiable as destructive without changing its confirmation or behavior.

#### Scenario: Provider configuration is shown
- **WHEN** the user views AI Provider settings
- **THEN** provider identity, technical values, editable fields, key source, and active configuration have a clear visual hierarchy while retaining their existing values and controls

#### Scenario: Related actions are shown
- **WHEN** a Settings section contains choose, reset, save, reveal, or remove actions
- **THEN** each action's visual emphasis reflects its primary, secondary, reset, or destructive role consistently with the other Settings categories
