## Context

Evidence from 2026-10-02, all from `~/.steno`:

| File | Start | Finalized | Title | Content |
|---|---|---|---|---|
| `WebEx_unknown_2026-10-02_13-00-41` | 13:00:41 | 13:03:13 | AWS-Fruitstand Bedrock Platform Weekly sync | `Access Code: 24827599987` |
| `WebEx_unknown_2026-10-02_13-13-13` | 13:13:13 | 13:15:46 | AWS: FS - Bedrock sync | `Access Code: ...`, `Ruchi Agrawal: brb` |
| `WebEx_unknown_2026-10-02_13-16-04` | 13:16:04 | 13:22:41 | AWS: FS - Bedrock sync | `Access Code: ...` |
| `WebEx_unknown_2026-10-02_13-22-53` | 13:22:53 | 13:30:48 | AWS: FS - Bedrock sync | `Access Code: ...` |

The diagnostic written at 13:22:41 shows the only in-meeting window as `AXWindow title="Webex multitasking floating window"` holding `Call duration` (23:30), the video grid, and the call buttons, and no caption tree.
The Window menu in the same dump lists `AWS: FS - Bedrock sync` as a second window.
The gaps between files (13:03 to 13:13, 13:15 to 13:16, 13:22:41 to 13:22:53) are windows in which only the floating window was visible and nothing was captured; the engine deletes an empty transcript at finalize and writes no sidecar for it, which is why no file is titled with the chrome string.
The 12:59:11 call start (from `Call duration`) means all four files belong to one call; the first is titled with the previous meeting's subject because WebEx still showed it.

The running client is WebEx 46.9.0.35800.
It is installed in an unusual way: `/Applications/Webex.app` is a 46.8 launcher stub (its own `Info.plist` reads 46.8.0.35631, dated 2026-09-11), and the 46.9 build is staged under `~/Library/Application Support/Cisco Spark/Webexteams_upgrades_arm/46.9.0.35800_*/Webex.app`.
The meeting process logs `binary_path=/Applications/Webex.app/Contents/MacOS/Webex` while its helpers (`WebexHelper`, `washost`) run from the staged 46.9 tree, and WebEx's own About reports 46.9.
Both trees carry the bundle id `Cisco-Systems.Spark` and the same helper set, so Steno's attach-by-bundle-id path is unaffected; a version read from `/Applications/Webex.app` is the stub's, not the client's.
WebEx 46.9 is native Cocoa (frameworks under `CiscoSparkPlugin.bundle`, no Chromium), so no `AXManualAccessibility` switch is involved.
The last real WebEx capture was the morning of 2026-09-11; WebEx updated that afternoon, and every capture since has been one or two lines of chat or info text.

## Goals / Non-Goals

**Goals:**

- One call yields one session, regardless of which WebEx window is showing it.
- The session's title is the meeting subject, even when capture began in the chrome window.
- Meeting-info rows never enter a transcript.
- The next meeting with captions on leaves a dump the 46.9 caption reader can be written from.

**Non-Goals:**

- The 46.9 caption reader. The user reports captions render in a separate panel at the bottom of the main meeting window, turned on from Meetings & Calls > Meeting & Call Controls > Start or stop closed captions (disabled outside a call); that subtree is not in today's dump. Writing a reader for an unseen layout would be a guess, and a wrong guess ships the same zero-capture behavior under a passing test. It is the follow-up change, built on the next dump.
- Splitting the 12:59 call from the meeting before it at the right boundary. The first file carries the previous meeting's title because WebEx showed it; `Call duration` resetting is the signal for that boundary and already exists.
- Repairing today's four files. They contain no speech; there is nothing to stitch.

## Decisions

### Chrome titles are generic in `TitleHygiene`, not filtered in the reader

`"webex multitasking floating window"` and `"webex"` join `TitleHygiene.junk`.
Same reasoning as `"webex meeting"` in `harden-webex-capture`: one owner of "what is generic", already case-insensitive, already consulted by the title-switch rule (`isReal` on both sides).
The reader's own `title != "Webex"` check stays, so the bare app name still falls back to `Webex Meeting` before hygiene sees it.
Alternative: match any title containing "floating window".
Rejected: a meeting can be named anything; an exact set of observed chrome strings cannot misfire on a real subject.

### Prefer the subject window; keep the richest-subtree tiebreak

`findMeetingWindow` ranks candidates by whether `TitleHygiene.isReal(clean(title))` holds, then by child count as before.
The chosen window is the one whose title the observation carries.
Caption search still walks all windows (`readAllCaptions(root)`), so a caption panel in another window is not missed; the subject window is only preferred for the title.
Alternative: read captions only from the chosen window.
Rejected: the user says the captions panel sits at the bottom of the main window, but until a dump shows it there, narrowing the search could lose it.

### A fallback-titled session adopts the first real title

`SessionCoordinator.advance` already declines to switch when one side is the fallback.
It now also replaces the session's title when the session holds the fallback and the observation carries a real one, returning `.continued` with the updated session.
`CaptureSession.title` becomes `var`; the engine already assigns `activeSession = session` on `.continued`, so the finalized sidecar carries the adopted title with no engine change beyond that.
The filename is fixed at session start and is not renamed: it carries the meeting id (empty for WebEx) and the start time, not the title.
Alternative: rename the transcript on adoption.
Rejected: the writer holds the path; renaming mid-session adds a failure mode for no gain, since the Notes list reads the title from the sidecar.

### Denylist: compare like with like

`floatLabelDenylist` entries drop their trailing colons and are compared against the lowercased speaker with `==` or `hasPrefix`.
The list is otherwise unchanged.
`"Status: Connected"` was only ever rejected because `Status` has no space; the new test pins the denylist itself with `Access Code`, which has one.

### The diagnostic: every window, deeper, and not suppressed by a stray line

Three changes, all to make the next dump sufficient on its own:

- `maxDepth` 16 to 40, `maxNodes` 4000 to 20000. The Sep 11 good capture and the `Captions` group search use depth 16; a panel nested inside a split view in the main window can sit deeper. The file is local and throttled to once a minute.
- The dump marks the window the reader chose (`<- chosen`), so the next read shows at a glance whether the captions panel was in a window the reader passed over.
- The trigger becomes "a meeting window exists and no caption container was found", not "zero lines read". Today the overlay reader's info-row match made `lines` non-empty, which would have suppressed the dump in exactly the meeting that needed it. With the denylist fixed that particular row no longer counts, but chat-shaped text can still look like a caption, so the trigger is tied to the structured readers (panel group or hub cells) finding nothing.

### The captions menu item is recorded, enabled state included

The 2026-10-02 dump already held `AXMenuItem title="Start or stop closed captions"` under the app's menu bar, but the dump omits each node's enabled state.
WebEx disables that item outside a call and enables it inside one, so its state says whether WebEx itself considers the call live, independent of which window is showing.
The dump now prints `enabled=false` on any node that reports `AXEnabled` false, so the next read shows the toggle's state directly.
It does not prove captions are on (the item toggles, it is not a checkbox), and Steno does not use it as a capture signal; it is diagnostic only.

### Testing

Fixtures are transcribed from the 2026-10-02 dump: the floating window (title, `Call duration`, video grid, call buttons) and a sibling main window titled `AWS: FS - Bedrock sync`.

- `CaptureTests`: replay the day's sequence through `SessionCoordinator` (subject, chrome, subject, chrome, subject, with `Call duration` climbing) and expect one `.started` and only `.continued` afterward; a session started under the chrome title adopts the subject.
- `AXReaderTests`: `findMeetingWindow` picks the subject window over a richer chrome window; the floating-window fixture alone yields the fallback title; an overlay `Access Code: ...` row yields no caption; the diagnostic render marks the chosen window and reaches depth beyond 16.
- `CaptureEngineTests`: an engine fed chrome then subject observations finalizes once, and the sidecar title is the subject.
- Each fault-injected.

## Risks / Trade-offs

- [A real meeting is titled exactly "Webex"] → It already fell back to `Webex Meeting` before this change; no regression.
- [Title adoption hides a real switch] → Adoption only replaces the fallback; a session with a real title still switches on a different real title, as before.
- [Bigger dump] → Bounded by `maxNodes` and the one-minute throttle; local only, already documented as possibly containing caption text.
- [Captions still not captured after this change] → Stated plainly in the proposal and STATUS; the split fix alone is still worth shipping because it stops the Notes list filling with fragment rows, and the next dump is what the reader needs.

## Migration Plan

No data migration.
Rollback is a revert.

## Open Questions

- Where exactly the 46.9 captions panel sits, and in which process. Answered by the next dump.
