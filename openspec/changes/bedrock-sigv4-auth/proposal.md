# Authenticate to Bedrock with AWS SigV4

## Why
Summarization still produced no file. Claude on AWS Bedrock cannot be reached
from Steno with a bearer token: a live check showed the stored Bedrock API key
returning HTTP 403 on the public bedrock-runtime endpoint and HTTP 401 on the
Bedrock Mantle Anthropic Messages endpoint. NoteBuddy, the reference app, never
calls the Bedrock HTTP API at all; it shells out to a developer CLI that carries
the developer's own identity, which is not portable to a pure-Swift, no-CLI app.

A direct check confirmed the working path: the AWS CLI reached
`global.anthropic.claude-sonnet-4-6` on `bedrock-runtime.us-west-2.amazonaws.com`
using SigV4 request signing with credentials from a named AWS profile. SigV4 is
therefore the only authentication that works for Claude on Bedrock from this app.

## What Changes
- A new Amazon Bedrock runtime provider signs InvokeModel requests with AWS
  Signature Version 4 (service `bedrock`) and sends the native Anthropic body
  wrapped in the Bedrock invoke envelope.
- AWS credentials are resolved at call time from environment variables, a static
  profile, or a profile `credential_process` (for example isengardcli), and are
  never persisted. The settings key reference gains an AWS profile pointer.
- The built-in defaults become the Bedrock runtime SigV4 provider, the
  `https://bedrock-runtime.us-west-2.amazonaws.com` endpoint, and the AWS profile
  `001`.
- Loading settings self-heals an older file that points a Claude model at a
  Bedrock endpoint through a non-SigV4 provider: it is rewritten to the Bedrock
  runtime SigV4 provider and the `bedrock-runtime.<region>` endpoint, preserving
  the region and any already-configured AWS profile, with no manual step.
- This supersedes the earlier Bedrock Mantle Anthropic Messages routing, which a
  live check proved does not authenticate with the available bearer key.

## Impact
- Affected capabilities: transcript-summarization.
- Affected code: new AWSSigV4, AWSCredentialResolver, and BedrockRuntimeProvider;
  ProviderFamily and KeyReference gain a SigV4 family and an AWS profile
  reference; the coordinator factory, settings defaults, the load-time migration,
  the settings model, and the Settings view are updated. No capture change.
- User effect: relaunching the app repairs a stale settings file automatically;
  the next Summarize run signs a Bedrock request with the local AWS profile and
  returns a summary. A working AWS profile (isengardcli or Midway) is required.
- Deferred: a full profile-editing Settings UI (the active profile is read-only
  in this slice) and named-profile SigV4 via the AWS SDK.
