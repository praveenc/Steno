## MODIFIED Requirements

### Requirement: Recording meeting in the list
The Notes surface SHALL recognize the meeting Steno is recording by its transcript file, and SHALL title its row with the live session's captured title when that title is real, so the row matches the capture status capsule instead of showing the file's meeting identifier.
The stats strip's No summary figure and the no-summary filter SHALL NOT count or list the meeting being recorded, because it cannot have a summary yet.

#### Scenario: The row carries the live title
- **WHEN** Steno is recording a meeting titled "Q4 planning with platform leads" whose transcript file is named by meeting identifier "m-1"
- **THEN** the list row for that transcript reads "Q4 planning with platform leads"

#### Scenario: The live meeting is not a meeting with no summary
- **WHEN** Steno is recording a meeting and the user views the stats strip or turns on the No summary filter
- **THEN** the No summary figure does not count it and the filtered list does not show it

#### Scenario: A session that captured nothing leaves no row
- **WHEN** Steno was recording a meeting that ends without a single caption line, so its empty transcript file is removed
- **THEN** the list no longer shows a row for it, without the user pressing Refresh
