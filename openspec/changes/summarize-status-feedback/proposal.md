# Summarize status feedback

## Why
The Notes surface runs the real summarization pipeline, but it shows nothing
when a run fails, is skipped, or has no provider key: only a brief spinner and,
on success, a status icon. A failing summary looks identical to a dead button,
so the user cannot tell what happened. Meanwhile the provider throws away the
HTTP response body on failure, keeping only the status code, so even the Record
surface cannot name the real cause (an unsupported model, an invalid token).
Settings also never names the active provider, which for phase 1 is Amazon
Bedrock through the Mantle endpoint.

## What Changes
- The Notes surface shows a single summarization status banner covering every
  outcome (summarizing, done, failed with reason, skipped, not configured), plus
  an indeterminate progress bar while a run is underway.
- Record and Notes share one status view so their wording never drifts.
- Summarization HTTP failures include a trimmed snippet of the provider response
  body, so the surfaced reason names the real cause instead of a bare code.
- Settings shows a friendly name for the active provider (for example Amazon
  Bedrock), derived from the configured endpoint.

## Impact
- Affected capabilities: notes-browser, summarization-settings,
  transcript-summarization.
- Affected code: NotesView, RecordView, a new shared SummarizationStatusView,
  SettingsView, SummarizationSettingsModel, OpenAICompatibleProvider,
  AnthropicMessagesProvider, SummarizationError.
- No change to the capture path, the pipeline order, or the single-flight guard.
