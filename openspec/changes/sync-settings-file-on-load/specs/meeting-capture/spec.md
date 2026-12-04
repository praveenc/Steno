## MODIFIED Requirements

### Requirement: Configurable grace window
The leave and rejoin grace window SHALL default to 15 seconds and SHALL be configurable by the user from Settings within a bounded range of 15 to 180 seconds, in 15 second steps. A change to the grace window SHALL apply to the running capture without requiring a relaunch and SHALL persist across launches. A stored value written before the 15 second floor existed that equals the old 30 second floor SHALL load as 15 seconds, once. Whenever loading changes a stored value (that move, clamping, or rounding to a step), Steno SHALL write the settings file at launch, so the file always says what Steno uses; a settings file that already matches, or one that does not exist, SHALL NOT be written.

#### Scenario: Default grace window
- **WHEN** Steno runs without a stored grace window preference
- **THEN** it uses a 15 second leave and rejoin grace window

#### Scenario: User changes the grace window
- **WHEN** the user sets a new grace window value in Settings
- **THEN** the running capture uses the new value and the value persists to the next launch

#### Scenario: Grace window stays in range
- **WHEN** a stored or entered grace window value falls outside 15 to 180 seconds or between steps
- **THEN** Steno rounds it to the nearest 15 second step and clamps it into that range

#### Scenario: The wait steps down to 15 seconds
- **WHEN** the user presses the Settings stepper's down arrow from any value
- **THEN** the wait moves down in 15 second steps and stops at 15 seconds

#### Scenario: The old floor moves to the new one
- **WHEN** Steno loads a settings file written before this change that stores a 30 second wait
- **THEN** it uses 15 seconds, and a 30 second wait the user chooses afterwards is kept

#### Scenario: The file says what Steno uses
- **WHEN** Steno launches with a settings file whose wait loads as a different value (an old 30, an out-of-range value, or one between steps)
- **THEN** the file holds the value Settings shows and the engine uses before the user changes anything
