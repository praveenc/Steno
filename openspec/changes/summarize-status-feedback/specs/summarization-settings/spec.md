## ADDED Requirements

### Requirement: Active provider display name
The Settings surface SHALL show a friendly name for the active provider, derived
from the configured endpoint, so the user can see which provider will be used.

#### Scenario: Bedrock endpoint reads as Amazon Bedrock
- **WHEN** the configured endpoint is the Bedrock Mantle endpoint
- **THEN** Settings shows the provider as Amazon Bedrock

#### Scenario: Provider name follows the endpoint
- **WHEN** the configured endpoint host changes to another known provider
- **THEN** Settings shows that provider's name
