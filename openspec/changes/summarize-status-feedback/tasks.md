# Tasks

## 1. Shared status view
- [x] 1.1 Add `SummarizationStatusView` with the status switch and an
      indeterminate progress bar for the summarizing state.
- [x] 1.2 Replace Record's private status switch with the shared view.

## 2. Notes status and progress
- [x] 2.1 Show the shared status view as a bottom banner in Notes when the
      coordinator is not idle.
- [x] 2.2 Keep the per-row spinner for the row being summarized.
- [x] 2.3 Wire the banner "Open Summary" action to open the summary file.

## 3. Richer failure detail
- [x] 3.1 Add `SummarizationError.http(status:body:)` folding a trimmed body
      snippet into the message.
- [x] 3.2 Use it in OpenAICompatibleProvider and AnthropicMessagesProvider.
- [x] 3.3 Tests: both providers surface the code and the body on non-2xx.

## 4. Provider name in Settings
- [x] 4.1 Add `providerDisplayName` to the settings model, derived from the
      endpoint host.
- [x] 4.2 Show a Provider row in the Active Provider section.
- [x] 4.3 Tests: default endpoint reads Amazon Bedrock; a custom host follows it.

## 5. Verify
- [x] 5.1 swift build clean, full test suite green.
- [x] 5.2 Dash-clean, openspec --strict valid, app bundle signed.
