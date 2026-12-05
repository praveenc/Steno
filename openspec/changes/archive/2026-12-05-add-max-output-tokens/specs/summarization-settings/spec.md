## ADDED Requirements

### Requirement: Maximum note length
Steno SHALL persist a maximum note length, the most output tokens a provider may use for one note, with a default of 10240 tokens.
The value MUST stay between 1024 and 65536 tokens in steps of 1024; a stored value outside that range or off a step SHALL be clamped to the nearest step in range, and a settings file without the value SHALL yield the default.
A value changed while loading SHALL be written back to the settings file.
Settings > AI Provider SHALL show a "Maximum note length" stepper with the value in tokens (for example "10,240 tokens") only when the configured provider family sends the limit with its request: Anthropic (API key) and Amazon Bedrock (SigV4).
A change made with the stepper SHALL be saved at once and confirmed with the "Saved" mark.

#### Scenario: Default note length
- **WHEN** the settings file has no maximum note length
- **THEN** the maximum note length is 10240 tokens

#### Scenario: An out-of-range value is clamped and written back
- **WHEN** the settings file holds a maximum note length below 1024, above 65536, or off a 1024 step
- **THEN** Steno uses the nearest in-range step and writes it back to the file

#### Scenario: Stepping the value saves it
- **WHEN** the user steps Maximum note length in Settings
- **THEN** the new value is saved and "Saved" shows beside the section picker

#### Scenario: The row shows only where the limit is sent
- **WHEN** the configured provider is Kiro CLI (local login) or OpenAI-compatible
- **THEN** Settings shows no Maximum note length row
