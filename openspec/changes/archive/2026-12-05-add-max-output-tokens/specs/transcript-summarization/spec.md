## ADDED Requirements

### Requirement: Configured output limit and cut-off notes
The Anthropic Messages and Bedrock SigV4 providers SHALL send the configured maximum note length as `max_tokens`, and no fixed limit.
Both providers SHALL read the response's `stop_reason`.
When it is `max_tokens`, Steno SHALL still write the note, SHALL report a done status that carries the limit the note stopped at, SHALL log the attempt as done with the detail "Note was cut off at N tokens; raise Maximum note length in Settings", and the Notes list SHALL show that message once in a dismissible banner.
Any other or missing stop reason SHALL report a plain done status with no detail.

#### Scenario: The request carries the configured limit
- **WHEN** a summary runs through Anthropic (API key) or Amazon Bedrock (SigV4) with a maximum note length of N
- **THEN** the request body's `max_tokens` is N

#### Scenario: A note that hit the limit is marked cut off
- **WHEN** the provider response has stop reason `max_tokens`
- **THEN** the note is written, the status is done with the limit, the log line carries the cut-off detail, and the Notes banner shows it

#### Scenario: A complete note is not marked
- **WHEN** the provider response has any other stop reason, or none
- **THEN** the status is done with no limit and the log line has no detail
