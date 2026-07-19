# Design

## Progress is indeterminate, on purpose
Summarization is a single non-streaming request to the provider, so there is no
token-level progress to report. A determinate percentage would be fabricated.
The honest signal is an indeterminate linear progress bar (a barber-pole) shown
only while status is `summarizing`, paired with a short label. Real streaming
progress would require an SSE transport and a provider rework, which is out of
scope here and can be a later change.

## One shared status view
Record already renders the coordinator status inline. Rather than duplicate that
switch in Notes, the switch moves into a `SummarizationStatusView` that takes the
status and an "open summary" closure. Record and Notes both render it, so their
wording and iconography stay identical by construction.

## A single banner is accurate for Notes
The coordinator is single-flight: at most one summarization runs at a time, and
`status` reflects the active or most recent run. So one banner at the bottom of
the Notes surface accurately describes the whole tab. Per-row, the Summarize
button is still replaced by a small spinner for the row being summarized, so the
user can see which meeting is running while the banner explains the phase.

## Failures carry the provider response
`SummarizationError.http(status:body:)` builds a `.noAccess` error that folds a
trimmed (<= 300 char) UTF-8 snippet of the response body into the message. The
body is provider error text, never the request token, so this is safe to show
and to record as `status`. Both providers use it. The coordinator already maps
`.noAccess` to a `failed` status, so the detail flows to the UI with no extra
wiring.

## Provider display name is derived, not hard-coded
`SummarizationSettingsModel.providerDisplayName` maps the endpoint host to a
friendly label (Amazon Bedrock, Anthropic, OpenAI, OpenRouter), falling back to
the host or "Custom provider". Deriving it keeps the label honest if the
endpoint is ever changed, and it is unit tested.
