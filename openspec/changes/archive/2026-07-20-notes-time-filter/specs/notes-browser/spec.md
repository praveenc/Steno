## ADDED Requirements
### Requirement: Filter meetings by time window
The Notes surface SHALL provide a time-window filter with the options This Week,
This Month, and All, defaulting to All. The filter SHALL narrow the listed
meetings to those whose start time falls in the selected window before the weekly
grouping and any search are applied. When a window other than All hides every
meeting and no search is active, the Notes surface SHALL show a distinct empty
state that names the window rather than a blank list.

#### Scenario: This Week narrows the list
- **WHEN** the user selects This Week
- **THEN** only meetings whose start time falls in the calendar week containing today remain listed

#### Scenario: This Month narrows the list
- **WHEN** the user selects This Month
- **THEN** only meetings whose start time falls in the calendar month containing today remain listed

#### Scenario: All shows every meeting
- **WHEN** the user selects All
- **THEN** every recorded meeting is listed, as before

#### Scenario: A window that hides everything shows a labeled empty state
- **WHEN** the selected window hides every meeting and no search is active
- **THEN** the Notes surface shows an empty state that names the window and points at All, rather than a blank list

### Requirement: Show meeting counts
The Notes surface SHALL show a stat line above the list with the total number of
meetings currently shown, after the time window and any search are applied, and
SHALL show the number of meetings in each weekly section on that section's header.

#### Scenario: The stat line reflects the shown meetings
- **WHEN** the Notes surface lists meetings under the current window and search
- **THEN** a stat line above the list shows the total number of meetings currently shown

#### Scenario: Each week header shows its meeting count
- **WHEN** a weekly section lists one or more meetings
- **THEN** that section's header shows how many meetings it contains
