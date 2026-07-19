## Context
Claude on AWS Bedrock must be reached with SigV4 request signing; a bearer key
returns 403/401 and the CLI-identity path used by the reference app is not
portable to a pure-Swift app. Steno's provider seam already isolates the network
behind an HTTPTransport, so a new provider slots in without touching capture.

## Goals
- Sign Bedrock InvokeModel requests correctly, verified against AWS known-answer
  vectors, with no long-lived secret stored.
- Resolve AWS credentials the way the AWS CLI does, in a slice sufficient for a
  developer machine: environment variables, a static profile, or a profile
  `credential_process`.
- Repair an already-installed app's stale settings automatically on launch.

## Decisions
- Service name is `bedrock` and the endpoint is the public
  `bedrock-runtime.<region>.amazonaws.com` InvokeModel path, matching the working
  AWS CLI call.
- The Bedrock body is the native Anthropic Messages shape (content as an array of
  typed text blocks) wrapped with `anthropic_version: bedrock-2023-05-31`, not the
  Mantle or OpenAI shape.
- The key reference gains `awsProfile(String)`. The coordinator's key guard is
  reused unchanged: KeyResolver returns the profile name as a non-empty sentinel,
  so the guard passes and real credential resolution (and any failure) happens in
  the provider and surfaces as a recorded failure status.
- credential_process runs on a background queue wrapped in a continuation, with
  stderr drained on a separate queue to avoid a pipe-buffer deadlock. Absolute
  paths in the config avoid the GUI-launch PATH problem.
- The load-time migration keys on a Bedrock host plus a Claude model and any
  non-SigV4 family, preserving the region from the old host and any configured
  AWS profile.

## Risks / trade-offs
- The active AWS profile must stay authenticated (isengardcli or Midway); an
  expired session surfaces as a failure status, which the UI now shows.
- A full profile-editing UI and AWS SDK based SigV4 are deferred; the active
  profile is read-only in Settings for this slice.
