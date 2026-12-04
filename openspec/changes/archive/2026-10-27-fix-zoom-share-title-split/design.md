## Context

Evidence, all from `~/.steno` on 2026-10-26 and 2026-10-27:

- Transcripts and sidecars: today's `FS SBR` call (08:29:38 to 10:36:19) is 24 files whose sidecar titles alternate `FS SBR` and `Kyla Wisniewski's screen, selected`.
  Each file was finalized within three seconds of the next one starting, which is the coordinator's `.switched` path, not a grace timeout.
- Zoom diagnostic dumps written at 17:02Z and 17:48Z, while captions were out of reach during the share.
  The meeting window carries a view-tab strip: `menu button desc="Change screen"`, `AXUnknown desc="Meeting"`, and `AXUnknown desc="Kyla Wisniewski's screen, selected"` (children: an `AXButton` with the same description and `menu button desc="options for Kyla Wisniewski's screen"`).
  In the 17:48Z dump the share sits in its own `Zoom Meeting` window whose first `AXUnknown` child is that tab.
  In the meeting windows of these dumps the topic `FS SBR` appears only as a toolbar `AXButton`.
- `ZoomMeetingSource.readTitle` returns the first `AXUnknown` child of a meeting window whose description is longer than three characters and not on `skipTitleMarkers`, so window order on a given poll decides whether it reads the tab label or the topic.
- `TitleHygiene` lists `meeting` and `meeting, selected` (the strip's meeting tab) as generic, but nothing covers `<name>'s screen`.
- The same label shape split 2026-10-26's `Fruitstand - Weekly All Team Call`, `FS Support Staff Meeting`, and `2027 ES Strategy`, and titled one 2026-09-17 transcript (`Chaitra Mathur's screen, selected`).
  Zoom also truncates long names in the label (`Rodolfo Rodriguez...'s screen, selected`).
- Silence is not a factor: a meeting that is still observed never times out, whatever its caption rate.

## Goals / Non-Goals

**Goals:**

- A screen share never splits a meeting, whichever tab is selected and whichever window Zoom lists first.
- The meeting keeps its topic as the title through a share; a capture that begins mid-share adopts the topic once Zoom shows it.

**Non-Goals:**

- Repairing the transcripts and notes already split on 2026-10-26 and 2026-10-27; that is a one-off data operation with backups, outside the code change.
- Reading the topic from Zoom's toolbar button during a share. Which `AXButton` is the topic is positional in these dumps, so a reader for it would be a guess.
- The connected-time countdown normalization (see Open Questions).

## Decisions

### The share-view label is generic in `TitleHygiene`, not skipped in the reader

`TitleHygiene.clean` returns the fallback for a label that, lowercased and with a trailing `, selected` removed, ends with `'s screen` (straight or curly apostrophe).
This follows `harden-webex-capture` and `fix-webex-session-splits`: one owner of "what is generic", already case-insensitive, already consulted by the title-switch and title-adoption rules, and by note title parsing.
With the label generic, a flip to it is not a switch (the rule needs two real titles), a flip back is not a switch (same topic), and a session that started under it adopts the topic through the existing fallback rule.

Alternative: add the label to `ZoomMeetingSource.skipTitleMarkers` so the reader keeps looking.
Rejected: the reader would then reach the next `AXUnknown` (`Meeting`, also generic) or nothing, so it gains no title in these dumps, and the label would stay a real title anywhere else it is cleaned.

Alternative: debounce title switches (require the new title for several polls).
Rejected: the label held for up to eight minutes at a time (09:02 to 09:10), so any debounce short enough to split a real back-to-back meeting would still split these.

### Match the shape, both tab states

The unselected form (`Kyla Wisniewski's screen`) is matched as well as the selected one, though no dump shows it yet: the strip's other tab reads `Meeting` while the share is selected, and `Meeting, selected` is already a known generic label, so the share tab most likely drops `, selected` when the meeting view is active.
A suffix match on `'s screen` accepts any name, including Zoom's truncated ones.

## Risks / Trade-offs

- [A real meeting titled `<something>'s screen`] would be recorded under the fallback until another real title appears. → No observed title has this shape; the personal-room titles that do contain an apostrophe (`Mohamed Omar's Zoom Meeting`) do not end in `'s screen`, and a test pins that.
- [Back-to-back meetings where the second is joined mid-share] previously split on the label by accident; now the boundary waits for the second meeting's topic, a meeting-id change, or a connected-time reset. → The label never identified a meeting, so it is the wrong signal; in the 2026-10-27 meeting the reset signal was inert (below), which is the follow-up that closes this.

## Migration Plan

None: no file format or settings change.
Existing sidecars keep their stored titles; `MeetingContext` checks stored titles with `isReal`, which does not re-clean them.

## Open Questions

- The 2026-10-27 meeting showed `Time remaining, 50:27:26`, not the free plan's 40-minute countdown or `My connected time`, so `parseConnectedElapsed` returned `max(0, 2400 - 181646) = 0` on every poll and the connected-time reset could not fire.
  Back-to-back untitled Zoom meetings that show such a countdown would merge; whether it is account-wide or per-meeting is not known (the 2026-10-22 `FS SBR` meetings did split on a timer reset).
  A countdown with an unknown cap needs its own rule (for example, a reset is the remaining time jumping up), so it is a separate change.

## Notes moved from STATUS.md (2026-12-04)

Repair done outside the code: the 37 split transcripts from 2026-10-26 and 2026-10-27 were merged into 4 and re-summarized.
The originals and their 37 notes are in `~/.steno/split-repair-backup-2026-10-27/`.
