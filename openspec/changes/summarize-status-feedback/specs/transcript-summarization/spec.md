## ADDED Requirements

### Requirement: HTTP failures include the provider response detail
When a provider returns a non-success HTTP status, the summarization error SHALL
include the status code and a trimmed snippet of the response body, and SHALL NOT
include the request token.

#### Scenario: Non-success response carries the reason
- **WHEN** a provider returns a non-2xx response with an error body
- **THEN** the recorded failure includes the status code and a snippet of that body

#### Scenario: The token is never included in the error
- **WHEN** a provider request fails
- **THEN** the recorded failure message does not contain the request token
