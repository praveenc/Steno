## MODIFIED Requirements

### Requirement: Filter meetings with no summary
The stats strip's Meetings and No summary figures SHALL be one choice of which meetings the list shows: Meetings lists every meeting and No summary narrows the list to meetings with no summary, after the Library item and search are applied, dropping week sections left empty.
The chosen figure SHALL appear selected, and clicking either figure SHALL show its meetings; clicking the chosen one SHALL leave the list as it is.
Choosing a Library item SHALL show every meeting in it.
While No summary is chosen, the window subtitle SHALL say the count is of meetings with no summary.
The stats strip figures SHALL keep counting the full selection while the filter is on, so they do not change when it toggles.

#### Scenario: Turning on the filter
- **WHEN** the user clicks the No summary figure
- **THEN** only meetings without a summary remain listed, weeks with none are dropped, No summary appears selected and Meetings does not, and the subtitle reads "N meetings with no summary"

#### Scenario: Turning off the filter
- **WHEN** No summary is chosen and the user clicks the Meetings figure
- **THEN** every meeting in the Library item and search is listed again, and Meetings appears selected

#### Scenario: A Library choice shows every meeting
- **WHEN** No summary is chosen and the user chooses All Meetings, This Week, or This Month in the sidebar
- **THEN** every meeting in that item is listed and Meetings appears selected

#### Scenario: Stats hold still
- **WHEN** the user toggles the filter
- **THEN** the stats strip's figures do not change
