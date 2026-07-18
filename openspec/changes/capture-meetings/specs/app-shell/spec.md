## MODIFIED Requirements

### Requirement: Labeled placeholder content
The Notes and Settings surfaces SHALL each render an identifiable, labeled placeholder until their own feature change replaces it, so the shell remains verifiable before those features exist. The Record surface is defined by the `meeting-capture` capability and SHALL NOT show a placeholder.

#### Scenario: Unbuilt surfaces show placeholders
- **WHEN** the user views the Notes or Settings surface on a fresh build
- **THEN** that surface displays a placeholder labeled with the surface name
