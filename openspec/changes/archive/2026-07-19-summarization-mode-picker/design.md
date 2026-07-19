## Mode mapping

Summarization behavior is fully described by two persisted booleans: `enabled`
(the master switch) and `automaticOnEnd` (run at session end). The new control
collapses them into one user-facing choice:

- Off: `enabled = false`. Automatic-on-end is irrelevant while off, so it is left
  as stored and simply not consulted.
- Manual: `enabled = true`, `automaticOnEnd = false`. Summaries run only when the
  user asks from the Notes tab.
- Automatic: `enabled = true`, `automaticOnEnd = true`. Every meeting is
  summarized when it ends.

`SummarizationSettingsModel.mode` is a computed property: its getter derives the
mode from the two booleans (off when not enabled, else automatic when
automatic-on-end is set, else manual), and its setter writes both booleans and
persists. The existing `isEnabled` and `isAutomaticOnEnd` accessors stay so
current tests and any other callers keep working.

## View

The Settings Summarization section replaces the two toggles with a single picker
bound to `mode` over the three cases, and a footnote whose text follows the
selected mode so the effect is explicit ("Summarize on demand from the Notes
tab", and so on). No dashes in any copy.
