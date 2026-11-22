## Context

`SummaryPrompt.userContent` builds the user message for every provider: `Meeting title:`, `Platform:`, and `Date:` lines, a blank line, then `Transcript:` and the transcript text.
`SummarizationRequest.duration` is a `TimeInterval?` the coordinator fills from `MeetingContext.duration`, which is nil when no exact or plausible length is known.
`NotesBrowserModel.durationLabel` already formats a length for the meeting list: "45s", "12m", "1h 05m", "2h".

## Goals / Non-Goals

**Goals:**

- The model sees the meeting's length when Steno knows it, so the Appendix can report it.
- The header stays the same when the length is unknown.

**Non-Goals:**

- Writing the duration into the note's frontmatter (a separate, note-format decision).
- Deriving a duration where `MeetingContext` has none.

## Decisions

- **Reuse `NotesBrowserModel.durationLabel` for the format.**
  The note then states the same length the meeting list shows.
  Alternative: `DateComponentsFormatter` with a spelled-out style ("1 hour, 5 minutes"); it lost because it is locale-dependent, and the header's other lines are fixed-format.
- **Send the line only for a length of at least 60 seconds.**
  A shorter span means a near-empty capture, and "45s" in the Appendix of a substantive note would read as an error; the minimum transcript length already keeps most such captures out.
  Alternative: send any non-nil value; it lost on that misleading case.
- **Point the Appendix instruction at the header.**
  "When present in the transcript" would still tell the model to look only in the transcript; "from the meeting header or the transcript" makes the new line usable.

## Risks / Trade-offs

- [A model may restate the header verbatim instead of writing it naturally] → Accepted; the Appendix is a metadata list, and a literal "Duration: 1h 05m" fits it.
