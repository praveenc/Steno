# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

`fix-webex-session-splits`: implemented and validated on its branch, awaiting review before merge and archive.

**WebEx speech capture is still broken after this change.** It fixes the splitting and the junk lines; the caption reader for WebEx 46.9 needs one more meeting's diagnostic dump and is the follow-up change.

A 30-minute WebEx call on 2026-10-02 became four transcripts with no speech in them (229 bytes in total).
`Call duration` in the diagnostic dump read 23:30 at 13:22:41, so it was one call from 12:59:11.
The running client is WebEx 46.9.0.35800, staged under `~/Library/Application Support/Cisco Spark/Webexteams_upgrades_arm/` while `/Applications/Webex.app` is a 46.8 launcher stub with the same bundle id, so reading the version from `/Applications` is misleading.
WebEx 46.9 moves a live call between its subject-titled main window and `Webex multitasking floating window`; the chrome title was taken as a real subject, so each move was a title switch.
The chrome title is now generic, a fallback-titled session adopts the meeting's real subject without splitting, and the reader prefers the subject window.
Every line captured that day was `Access Code: ...` or chat, read by the overlay reader because its info-row denylist (entries ending in a colon, compared against a speaker without one) never matched; it now matches exactly.
Every WebEx transcript since WebEx updated on 2026-09-11 has been one or two lines of chat or info text; the Sep 11 morning capture (322 lines) was the last real one.
The user reports captions render in a separate panel at the bottom of the main meeting window, turned on from Meetings & Calls > Meeting & Call Controls > Start or stop closed captions, which WebEx disables outside a call; the dump now records that item's enabled state.
The diagnostic now walks every window to depth 40, marks the window the reader chose, and is no longer suppressed by a stray chat line, so the next meeting with captions on leaves the tree the reader needs.

Verified: warning-free build, 427 tests passing three runs in a row (up from 417), every new test fault-injected; the replay of the day's window sequence failed with four sessions before the fix.
Not verified: a live WebEx call staying in one transcript, which needs the next meeting.

## Recently shipped: static audit findings

`harden-audit-findings` (archived) took the first four priority groups of a static audit (the report and a per-finding disposition table archive with the change).
Security: the Bedrock provider no longer reads the resolved bearer key as an AWS profile name, helper stderr no longer reaches the error text or the log, and a damaged settings file loads with summarization off.
Session boundaries: a platform change splits, only the active platform's process holds a session, stopping the watcher and quitting both finalize, the saved-transcript hand-off lives on the app model so a closed window no longer stops automatic summarization, an exact 60 second timer drop splits, and the process grace never undercuts the configured grace.
Storage and transport: an hour-long request timeout, note paths probed until free and written atomically, a failed Keychain delete leaves the key referenced, and three writers made atomic.
Fourteen findings are deferred with reasons in its design; none were rejected.

## Recently shipped: Anthropic provider

`add-anthropic-provider` (archived) opened Anthropic (API key) as a third picker entry in Settings and guided setup.
The provider, the Keychain store, and the key entry UI already existed; the settings model had collapsed every non-kiro family to Bedrock, a scoping decision from the `kiro-cli-provider` change.
Selecting Anthropic sets the whole configuration at once and points the key reference at the stored Keychain key when one exists, else at `ANTHROPIC_API_KEY`.
Picker entries come from `ProviderFamily.selectable` so a test asserts the picker's exact contents.
Two latent faults fixed on the way: `removeKey()` reverting to the Bedrock profile under any provider, and `authScheme` inherited across a provider switch.
Not yet verified: a live summary with the user's real key, which is the first thing to do after the next install.

## Recently shipped: WebEx call duration

`webex-call-duration` (archived) reads the WebEx meeting window's `Call duration` timer (`AXStaticText`, `MM:SS`, found by the diagnostics from `harden-webex-capture` in the first live dump) as `connectedElapsed`, reusing Zoom's clock parser, so same-titled back-to-back WebEx meetings split on the timer reset like Zoom's do.
The same label also counts as an in-meeting signal; the old `Meeting duration` label is not emitted by current WebEx.
Still true: WebEx has no stable meeting id and no process-running override, and which of the three caption layouts current WebEx renders is unknown.
Not yet field-confirmed: an actual same-titled back-to-back WebEx split.
The same change pinned the build to Xcode through `Scripts/swift.sh` after a Command Line Tools update (2026-09-09, Swift 6.4) dropped the SwiftUI macro plugin and broke a bare `swift build`.

## Recently shipped: WebEx capture hardening

`harden-webex-capture` (archived) added `"webex meeting"` to the generic-title filter (the WebEx fallback label was being persisted as a real title, and title is WebEx's only session-split signal), added `WebexCaptureDiagnostics` mirroring Zoom and Slack, and scoped the lifecycle spec's screen-share and connected-time-reset guarantees to platforms that expose those signals. Field-tested for several days on a live WebEx; capture works once closed captions are on in the meeting.

## Recently shipped: SwiftUI layer hardening

`harden-swiftui-layer` (archived) fixed Command+, doing nothing when the main window is closed, moved the Notes list refresh off the main actor, removed three latent state hazards, consolidated the four capture-status derivations and three status layouts into one each, deleted seven unreferenced symbols, and added render tests over every surface. Two deviations are recorded in its archived `design.md`: `Text(timerInterval:)` was not adopted (it renders unpadded minutes where `CaptureTiming.elapsed` pads, and identical appearance was a goal), and `NotesBrowserModel`'s injectable `FileManager` was removed rather than threaded through the off-main-actor scan (`FileManager` is not `Sendable` and nothing injected a non-default instance). Four manual UI checks (Command+, with the window closed, Notes over a real archive, VoiceOver row navigation, a live meeting capture) remain unverified and are noted in the archived `tasks.md`.

## Recently shipped: native UI polish and Kiro timeout correction

`feat: polish the native app interface` (`polish-app-ui`, archived) refines the app shell, Notes hierarchy and actions, capture and summarization status, Settings navigation and composition, onboarding, and menu bar presentation using native SwiftUI controls, system typography, SF Symbols, semantic colors, and the existing Steno purple identity.
Settings now replaces the normal app sidebar with a focused Back to Notes and category rail rather than introducing a nested third column.
The installed-app review also exposed a Kiro CLI regression: the shared 180-second subprocess deadline was aborting valid large-transcript summaries and incorrectly suggesting login.
Kiro summary generation now has a bounded 20-minute deadline while short-lived credential helpers retain the three-minute default, and timeout guidance now suggests retrying rather than logging in.
The exact 175 KB transcript that repeatedly failed at 180 seconds completed through the signed installed app in 263 seconds and wrote its note.

## Recently shipped: connected-reset large-drop correction (follow-up 2)

`fix: split back-to-back meetings on a large timer drop, not a near-zero landing`
(fix-connected-reset-latent-join, archived): two back-to-back Zoom meetings (a 1:1, then a
group) merged into one transcript even though the connected-time reset exists to split exactly
this case. Both were untitled with empty ids, so the reset was the only available signal. The
previous follow-up (harden-meeting-boundary) had tightened the reset to require the new
meeting's first readable connected value be near zero (<=30s); in practice that value is tens of
seconds to a couple of minutes (join latency, timer render delay, poll interval, screen share
hiding the timer), so the near-zero ceiling silently blocked the split. Replaced the ceiling
with a large-drop rule: infer a new join when the elapsed-since-join timer drops by >=60s from a
substantial prior value (>=120s), regardless of the exact new value. The timer only decreases on
a genuine reset (climbs otherwise, returns nil not a low value when unreadable), so a large drop
is the distinguishing invariant. The non-physical reconnect-dip test was replaced with a
reconnect-keeps-counting test. Also repaired the affected user transcript: split
`Zoom_unknown_2026-08-07_07-30-21.txt` into the Jeffrey 1:1 (07:30) and Field PTAM (08:31) at
the true boundary (Jeffrey ends 08:29:40, Adrian starts 08:31:30); byte-perfect concat matches
the original SHA-256; backup at `~/.steno/merge-recovery-backup-2026-08-07/`.

## Recently shipped: meeting-boundary hardening (follow-up 1)

`fix: stop splitting a single meeting across a screen share or reconnect`
(harden-meeting-boundary, archived): the back-to-back split fix over-corrected and split single
meetings mid-session (two ~30-minute meetings each became two transcripts at an ~108s caption
gap). The Zoom AX diagnostic added by the previous change captured the cause: Zoom was in a
"zoom floating video window" state (popped-out video during a screen share or minimize) with no
"Zoom Meeting" window, no caption table, and no connected-time element, so all three
meeting-active signals were false and the session timed out on the 90s process-running grace.
Fixed by recognizing the floating video window as a meeting-active signal in `hasMeetingWindow`
(excluding the "Zoom Workplace" home window), keeping one session alive across a share. Also
hardened the connected-time reset to fire only on a near-zero landing (<=30s) from a
substantial prior value (>=120s), so a mid-meeting reconnect dip cannot false-split. This also
closes the earlier screen-share split for setups where the connected-time element disappears
once the video floats.

## Recently shipped: back-to-back meeting split fix

`fix: split back-to-back meetings into separate transcripts` (split-back-to-back-meetings,
archived): two Zoom meetings joined within the grace window (a noon call straight into a 1pm
call, under ten seconds apart) were captured into one two-hour transcript. The meeting id is
empty in practice (`readMeetingId` only works when the Meeting Info panel is open), so the
coordinator's only switch trigger (a different non-empty id) never fired, and the tiny gap sat
inside the grace window that bridges screen shares and AX dropouts. Fixed by adding two
id-independent boundary signals to the pure `SessionCoordinator`:

- Connected-time reset: `ZoomMeetingSource` parses "My connected time is HH:MM:SS" (and the
  free plan's "Time remaining, MM:SS") to elapsed-since-join seconds, monotonic within a
  meeting and reset toward zero on a new join; a decrease beyond a small tolerance is a switch.
  This catches the reported untitled/empty-id case.
- Title change: a non-empty title changing to a different non-empty title is a switch.

Normal advancement, jitter within tolerance, a missing timer, and a title dropping to empty are
all continuations, so a single meeting never fragments. Also added `ZoomCaptureDiagnostics`
(mirroring the Slack one): when a meeting is active but no captions are read (the screen-share
caption-miss case), it dumps the Zoom AX tree to `~/.steno/logs/zoom-capture-diagnostic.txt`,
throttled and capped. Data only, to base a later screen-share caption fix on the real tree.

Known gaps / follow-ups:
- The connected-time reset only fires when "Show my connected time" is enabled. Two untitled
  back-to-back meetings with the timer disabled would still merge; the title-change signal
  covers titled meetings.
- Screen-share caption reading is still not fixed; the new diagnostic captures the data needed
  to fix it exactly. Waiting on a real dump from a live shared meeting.
- `readTitle` returns "Untitled meeting" more often than it should; hardening it would let the
  title-change signal carry more load.

## Recently shipped: UI refresh and two fixes

Landed on the `feature/ui-refresh` branch, rebased onto main:

- `fix: reject an implausible mtime-based meeting duration`: a legacy transcript with no
  persisted duration and no caption timestamps fell back to (mtime minus filename start); a
  later file touch inflated that to, for example, 19 hours in the Notes list. The mtime
  fallback is now capped at 12 hours and returns no duration above it. Exact sources (sidecar
  duration, caption-timestamp span) are unaffected.
- `fix: remove the empty transcript left by a session that captured nothing`: a session that
  ended with no caption lines (for example a Slack huddle exposing no transcript) left the
  0-byte placeholder the writer creates up front, which polluted Notes and left a stuck
  "Transcript too short to summarize" banner from backfill. Finalize now deletes a zero-byte
  placeholder via `TranscriptStore.removeIfEmpty`.
- `feat: refresh the Notes surface and add menu bar and settings shortcut` (three archived
  OpenSpec changes, landed together because they share the shell wiring):
  - refresh-notes-surface: capture status moved from the sidebar bottom into a Notes header
    (pulsing state, meeting title with a running timer while recording), a compact toolbar
    indicator keeps it reachable on Settings, compact metadata-dense meeting rows, and a
    SwiftUI `BrandMark`. Lifecycle triggers moved to the always-mounted shell.
  - settings-keyboard-shortcut: standard Settings item bound to Command+comma selecting the
    in-window Settings surface; surface selection lifted into `AppModel`.
  - menu-bar-status: an always-present `MenuBarExtra` whose icon reflects capture state, with
    a popover of live status and quick actions. The app uses a single `Window` so it reopens
    cleanly from the menu bar; dock icon and window are kept (additive, not agent-mode).
  All three status presentations read one derived `CapturePillState` and open one detail
  popover, so there is no duplicated status logic.

## Recently shipped: hardening track

A six-part hardening pass triggered by recurring regressions while adding features. Each
shipped as its own change (build + full suite green on the host, committed in the git-ops
container):

1. `chore: CI gate` (no spec): GitHub Actions runs `swift build` + `swift test` on every
   push and pull request, so regressions surface automatically instead of by hand.
2. `test-ax-readers`: a thin `AXNode` seam plus fixture-backed tests now cover the
   per-platform Accessibility caption readers (Zoom, WebEx, Slack), previously verified
   only against a live meeting. This is the primary guard against the capture regressions.
3. `fix-session-context-pairing`: the engine emits a finalized transcript and its meeting
   context as one `SavedTranscript` value, closing a SwiftUI observation-ordering hazard
   that could summarize a transcript with a different meeting's title on a platform switch.
4. `crash-safe-transcript-write`: transcript rewrites are atomic (temp file plus rename),
   so an interrupted write cannot corrupt a meeting's transcript.
5. `harden-summarization`: a shared `SubprocessRunner` bounds kiro-cli and
   credential_process with a timeout (a hung child no longer stalls the single-flight
   queue), the pending queue is deduped by transcript URL, and credential_process is
   tokenized shell-style.
6. `notes-duration-cache`: meeting duration is persisted in the sidecar at finalize and
   preferred on refresh, so the Notes list no longer re-reads every transcript body to
   recompute an unchanging value.

The suite grew from 295 to 331 tests over the track.

## Recently shipped: screen-share transcript split fix

`fix: detect Zoom connected-time by value` (bd254ff): a screen share was splitting one
meeting into two transcripts. Root cause: Zoom exposes its connected-time timer as an
AXStaticText value (the same attribute captions are read from), but `hasConnectedTime`
searched only the AX description, so the screen-share lifeline never matched real Zoom.
When a share hid the meeting window and moved the caption table out of AX reach, the
observation went nil and the session finalized on the 90s process-running grace. Fixed
with a description-or-value element finder used for connected-time, plus a value-based
test matching how Zoom actually exposes the timer. This corrects an earlier review call
that wrongly judged the grace timeouts to be "not a live bug": the timeouts are fine, but
the signal meant to hold the session through them was silently failing.

## Recently shipped: richer summary notes

`feat: richer summary notes` (richer-summary-notes, archived): notes duplicated participants
(frontmatter `people:` plus a body `## Participants` section) and could show two titles (a
forced H1 above a leftover blockquoted copy the renderer did not recognize), and the summary
was thinner than a comparable tool (NoteBuddy) produces from the same transcript. Fixed by
stripping the participants section and any leading H1 (bare or blockquoted) from the rendered
body, and rewriting the shared prompt to request a comprehensive standalone note (executive
summary, background and context, per-topic discussion with decisions/outcomes, a
key-decisions rollup with rationale and dependencies, owner-grouped action items with
completion criteria, optional strategic considerations, risks, announcements, and an appendix
with metadata and an FAQ), keeping the evidence-first rules and adding a self-review pass.
Participants parsing is unchanged, so the frontmatter is still seeded. NoteBuddy's extra
richness beyond this comes from post-write MCP enrichment (calendar, people, tasks), which is
out of scope for Steno's local-only single-process model.

## Known follow-ups (not yet scheduled)

- `SummaryStore.index` still reads every note's frontmatter on each Notes refresh to match
  notes to transcripts. Caching that index is a larger change, deferred deliberately.
- The AX tree walk still runs synchronously on the main actor each poll; moving it off the
  main actor or capping node counts is a possible future performance change.
- The six capability specs still carry the placeholder `## Purpose  TBD` line from their
  archive scaffolding; a one-time cleanup could fill these in.

## History

Capture, summarization, notes browsing, onboarding, and settings are all shipped and
archived (see `openspec/changes/archive/` and `CHANGELOG.md`). The full suite is 295
tests. The one outstanding manual checkpoint from `capture-meetings` (a live-meeting end
to end check) is a runtime verification, not code work.
