## ADDED Requirements

### Requirement: OpenRouter summarization provider
The system SHALL offer an OpenRouter provider that sends one non-streaming request to `POST <endpoint>/chat/completions`.
The request SHALL carry the model, a system message with the summary instruction, a user message with the transcript, and `max_tokens` set to the maximum note length.
The request MUST authenticate with `Authorization: Bearer <key>` and SHALL carry `X-Title: Steno`.

#### Scenario: Request shape
- **WHEN** a summarization runs with OpenRouter, model `openrouter/free`, and a stored key
- **THEN** the request goes to `https://openrouter.ai/api/v1/chat/completions` with a bearer key, `X-Title: Steno`, the model, a system and a user message, and `max_tokens`

### Requirement: OpenRouter response handling
The OpenRouter provider SHALL read the note from the first choice's message content.
It SHALL mark the note as cut off when that choice's `finish_reason` is `length`.
It SHALL fail with the message of an `error` object in the response.
A non-success HTTP status SHALL fail with the status and the provider's response detail.

#### Scenario: Cut-off note
- **WHEN** the response's first choice has `finish_reason` `length`
- **THEN** the summary is marked as cut off at the configured token limit

#### Scenario: Error in a success response
- **WHEN** the response carries an `error` object with a message and no choices
- **THEN** the summarization fails with that message

#### Scenario: Rate limited
- **WHEN** OpenRouter answers HTTP 429
- **THEN** the summarization fails and the status names HTTP 429 with OpenRouter's message
