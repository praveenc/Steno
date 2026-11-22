## ADDED Requirements

### Requirement: Accent contrast in both appearances
Text and symbols drawn in the Steno purple SHALL reach at least 4.5:1 contrast against the window background in both light and dark appearance, so the purple adapts to the appearance rather than using one fixed value.
The Steno brand mark SHALL keep its fixed icon colors in both appearances.

#### Scenario: Purple text in light appearance
- **WHEN** Steno shows purple link or label text on a light window background
- **THEN** its contrast against that background is at least 4.5:1

#### Scenario: Purple text in dark appearance
- **WHEN** Steno shows purple link or label text on a dark window background
- **THEN** its contrast against that background is at least 4.5:1

#### Scenario: Brand mark keeps its colors
- **WHEN** the appearance changes between light and dark
- **THEN** the Steno brand mark is drawn with the same colors as the app icon
