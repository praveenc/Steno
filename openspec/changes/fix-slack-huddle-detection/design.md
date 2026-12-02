## Context

- Slack 4.53.292 (installed 2026-11-13) is running; Steno's Slack reader was last changed on 2026-07-21 (`645cbca`).
- Seven Accessibility dumps of Slack were taken 8 seconds apart during a test huddle on 2026-12-02 (07:29:24Z to 07:30:14Z), and three outside a huddle.
- During the huddle Slack had two windows:
  - The huddle window, titled `<channel> - Amazon - Slack`, with a `Child window toolbar`, the huddle gallery, a `Huddles actions` toolbar whose `Leave Huddle` button sits 12 levels below the window, and (once captions were on) a `Captions` tab panel holding an `AXList` with description `Transcript`, 15 levels down.
  - The main window, titled with the user's current view (`Slackbot (DM) - Amazon - Slack`, later with ` [Main] 🏠`), with a bottom bar of `AXStaticText "Huddle in "`, `AXStaticText "<channel>"`, and a toolbar holding `Bring huddle to front` and `Leave Huddle` (15 levels down), plus the channel header's `Leave huddle` (19 levels down).
- None of the three dumps outside the huddle has a `Leave Huddle` or `Leave huddle` button; none of the live buttons sits under an `AXList`, `AXOutline`, or `AXTable`.
- Each `Transcript` list item is an `AXGroup` holding an empty avatar group, a name group with one static text, and a text group.
  The text group holds one static text, or three while the line grows: older text, a lone space, newer text (Slack's `HuddleTranscribeEvent` renders `[older, " ", <span>newer</span>]`).
  The header item holds one group: `Captions are being generated in English (US). ` and a `Change huddle language` button.
- Slack's bundled JavaScript (`HuddleWindowComponent`) builds the `Huddle: {channelName} - {teamName} - Slack` title only when it is not rendered as a multi-view window (`isMva`); the multi-view window's title comes from the channel view.
- Full walk cost of an idle Slack main window from a test binary: about 650 nodes, 59 to 81 ms; skipping list, outline, and table subtrees: 180 nodes, 13 to 16 ms.

## Goals / Non-Goals

**Goals:**

- A Slack 4.53 huddle starts a session and captures its captions with speakers.
- One huddle stays one session while the user browses Slack.
- A growing caption becomes one transcript line, not a trail of partials.

**Non-Goals:**

- Opening the captions panel for the user.
- The capture poll's main-thread cost, handled on its own branch.

## Decisions

### An active huddle is a window with a Leave Huddle button

`findHuddleWindow` keeps its order of evidence: an `.active` title first, then (new) the first window whose tree holds an `AXButton` described `Leave huddle` (any case), then the ambiguous `.fallback` title.
The search skips `AXList`, `AXOutline`, and `AXTable` subtrees and the menu bar, and stops at depth 25.
Alternative: match the huddle window's title to the channel.
Rejected: the title is the channel's name, which also titles the main window when the user opens that channel, and it carries no huddle marker.
Alternative: detect the huddle gallery or toolbar by description (`Gallery`, `Huddles actions`).
Rejected: both are layout names; the leave control is the one element that exists exactly while the user is in a call, in every window state seen.

### The title comes from the bottom bar, not a window title

`readTitle` keeps the old reading for an `.active` title; otherwise it looks in every window for a static text `Huddle in` or `Huddle with` (trimmed) and takes the next sibling's value, giving `Huddle: <name>`, the same form as earlier Slack transcripts; otherwise it keeps a `.fallback` title as before, or returns empty, which `TitleHygiene` turns into the safe default.
Alternative: use the huddle window's title.
Rejected: picking it means telling the huddle window from the main window on every poll, and an untitled main window title would change on every navigation, which the coordinator treats as a new meeting.

### Captions are read per list item

`parseCaptionItems` unwraps single-child wrappers, then reads each item with exactly two text-bearing children as speaker (the first) and text (the second, runs joined with single spaces).
The flat parser runs only when no item reads, and now collapses spaces in what it joins.
Alternative: only collapse spaces in the flat parser.
Rejected: the flat parser tests each run as a possible speaker, and a growing line's newer run is often a short title-cased phrase (`Way I` was spoken in the test huddle).

### The overlay is read after the Transcript list

With the Captions panel closed, Slack draws captions over the huddle in the huddle footer, 18 levels down: a group of groups, each a name, a lone `:`, and the text runs (older, " ", newer while growing); a start event is a group with one text.
Read live on 2026-12-02 at 18:31Z with five captions from two speakers.
`readOverlayCaptions` finds the first group, outside list, outline, table, and menu bar subtrees, whose children are all groups and at least one reads as a caption, in the huddle window and then every window; it reads each child that holds exactly one lone `:` at the second position.
Alternative: parse it with the combined `Speaker: text` reader.
Rejected: the name and text are separate elements, and that reader is limited to huddle-titled windows.
The overlay fades each caption after five seconds and keeps the last few; at a 1.5 second poll each caption is seen at least three times, and a fast talker's lines can still scroll off between polls.

### The combined fallback needs a huddle-titled window

`readCaptions` runs the combined `Speaker: text` scan only when the huddle window's title classifies as `.active` or `.fallback`, which is every window it ran in before this change.
A huddle found by its leave button may be the main window, whose chat holds lines of the same shape.

### The live poll writes the diagnostic, not the reader

`currentObservation` calls `SlackCaptureDiagnostics.dumpIfStale` when the reader returns no lines; `readCaptions` writes nothing.
Alternative: inject the diagnostics file location into the reader.
Rejected: the reader would still do file input and output, and every test would have to pass a location; Zoom and WebEx already write from `currentObservation`.

### Property tests with a seeded generator

The tests generate Slack 4.53 trees and caption growth from a seeded SplitMix64 generator, so a failure names the seed that reproduces it; no package is added.

## Risks / Trade-offs

- [Slack renames the leave control or localizes it] → No huddle is seen, as today; the new Slack diagnostic only runs once a huddle is found, so the next miss needs another live dump.
- [A channel named with `caption` or `transcript`] → The keyword container search can still pick its message list when the huddle shows no captions; unchanged by this change.
- [The walk runs every poll while Slack is open] → About 13 to 16 ms on an idle main window from a test binary; measured again after install.
- [A same-speaker utterance that starts with an earlier one's text] → The accumulator merges them, as on every platform; unchanged.
