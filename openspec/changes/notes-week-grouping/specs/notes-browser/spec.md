## ADDED Requirements

### Requirement: Group meetings by week
The Notes surface SHALL group listed meetings into sections by calendar week, ordered newest week first, keeping meetings most recent first within a week. Each section header SHALL show a relative label for the current week ("This Week") and the previous week ("Last Week"), a date range for older weeks, and the week number as a secondary detail.

#### Scenario: Meetings group into weekly sections
- **WHEN** the Notes surface lists meetings that fall in different calendar weeks
- **THEN** each week is a separate section, ordered newest week first, with meetings most recent first inside it

#### Scenario: The current and previous weeks are labeled
- **WHEN** a section holds meetings from the week containing today or the week before it
- **THEN** its header reads "This Week" or "Last Week" and still shows the week's date range and week number

#### Scenario: Older weeks show a date range
- **WHEN** a section holds meetings from a week older than the previous week
- **THEN** its header shows the week's date range and week number

### Requirement: Filter meetings by search
The Notes surface SHALL provide a search field that filters the listed meetings by title and platform, case-insensitively, and SHALL show a no-results state when no meeting matches the search.

#### Scenario: Search filters the list
- **WHEN** the user types text into the Notes search field
- **THEN** only meetings whose title or platform contains that text, ignoring case, remain listed

#### Scenario: No matches shows a no-results state
- **WHEN** a search matches no meeting
- **THEN** the Notes surface shows a no-results state rather than an empty list
