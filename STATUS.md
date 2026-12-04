# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

None. `main` at `d1a7b1e` is installed in `/Applications` (byte-identical build, 2026-12-04 10:40); 535 tests pass; no open OpenSpec changes; no branches but `main`.

Waiting on live checks:

- The first Zoom meeting on this build is the first in-meeting run of `fix-capture-poll-cost` (merged before one, at the owner's request).
  Expect a normal `Zoom_*` transcript with speakers; run `Scripts/measure-poll.sh 30` during it, expecting a few percent of the main thread.
  If captions go missing, the capture roots' menu-bar skip is the first suspect (`axAppRoot(bundleId:includeMenuBars:)`).
- The first Slack huddle on this build is the first live run of the caption-revision merge (`TranscriptAccumulator.revises`); captions must be on.
- Not seen live yet: the capture popover's "Summarizing with ..." line (snapshot only) and the still watching dot (tests only).

Deferred by the owner: capturing a meeting with captions off (audio transcription with SpeechAnalyzer; no speaker names, needs Microphone permission), as its own change.

## Recently shipped: Settings feedback and the summarizer line

`settings-feedback-and-summarizer-line` (archived, merged 2026-12-04): a "Saved" mark beside the Settings section picker for two seconds after any change (settings never post notifications); "Summaries are written by" in Settings > General and "Summarizing with ..." in the capture popover; the watching dot's halo drawn from the clock, so the dot no longer slides in from outside the capsule.
`sync-settings-file-on-load` (archived, merged 2026-12-04): a settings value changed on load (the one-time 30 to 15 move, a model bump) is written back at launch, so the file always says what Steno uses.

## Recently shipped: capture poll cost

`fix-capture-poll-cost` (archived, merged 2026-12-04): the poll took 18 to 33 percent of the main thread with Zoom and Slack idle (370 ms per poll with the screen locked).
It now reads each Accessibility value once per poll, skips menu bars for capture (the diagnostics keep them), and drops the self-child a locked screen adds.
Installed, Zoom and Slack open and idle, unlocked: 2.2 percent (28 ms per poll), from 10.8 percent (136 ms).

## Recently shipped: No summary filter exit

`fix-no-summary-filter-exit` (archived, merged 2026-12-04): with No summary on, the Meetings figure and the sidebar did nothing, leaving a small x as the only way back.
Meetings and No summary are now one choice of list, and a Library choice shows every meeting; checked through Accessibility in the installed app.

## Recently shipped: no-captions warning and a 15 second wait

`warn-when-captions-off` (archived, merged 2026-12-04): a 2026-12-03 Slack huddle (11:57 to 11:59) left no transcript because captions were never turned on (Slack's log has no `rooms.startTranscription` that day), and Steno only reads captions.
A meeting live for 15 seconds with no caption line now shows `No captions` in the capture status and posts one notification naming the platform.
The wait after captions stop defaults to 15 seconds and steps 15 to 180 by 15; a settings file from before this change storing 30 (the old floor) loads as 15 once.
Installed 2026-12-04 09:28: Settings reads 15 seconds. Not yet seen live: a meeting with captions off (captions stay on for now; capture without captions is a later change).

## Recently shipped: Slack 4.53 huddles

`fix-slack-huddle-detection` (archived, merged 2026-12-03): Slack 4.53.292 titles a huddle's window after its channel, so Steno saw no huddle (missed: 2026-12-01 11:06 to 11:44).
Steno now finds a huddle by its Leave Huddle button, titles it `Huddle: <name>` from the bottom bar, and reads the Captions panel and the overlay shown when the panel is closed.
Also: growing captions split into runs are joined; a recognizer's revisions of a growing caption merge into one line on every platform (replayed over the saved transcripts: Zoom 54,202 to 41,615 lines, WebEx 1,229 to 844, Slack 2,313 to 1,154); an empty session leaves no Notes row; Slack tests no longer overwrite `~/.steno/logs/slack-capture-diagnostic.txt` (the 2026-11-22 file was test output).
Live: the 2026-12-02 23:15 huddle was captured with title and speaker, but with revision duplicates; the merged build fixes those (its 45 dumps replay to three lines) and has not yet run a live huddle.

Also waiting on one live check:

The next WebEx call is the first live run of the WebEx screen-text caption reader (`fix-webex-caption-capture`, landed 2026-11-22); no WebEx transcript since 2026-11-20.
Before it: captions on, and captions at the bottom of the meeting window, not popped out. Screen Recording is granted, and since builds are signed with a stable certificate (2026-11-22) rebuilds keep it; Settings > General shows the grant.
Expect speech in `~/.steno/transcripts/WebEx_*`, one name per speaker, and no chat lines.
If the transcript is empty, read the `Last caption OCR:` line in `~/.steno/logs/webex-capture-diagnostic.txt`; it names the stage that failed (pid or frame, permission, window match, capture, or recognition).
During the same call, run `Scripts/measure-poll.sh 60` once captions are flowing: it samples the running app and prints the capture poll's share of the main thread.
That number decides whether the Accessibility walk moves off the main thread; with no meeting it is 0.8 percent (about 9 ms per 1.5 s poll, 2026-11-22).

## Recently shipped: signed builds keep their permissions

`Scripts/bundle.sh` signs with a self-signed certificate, "Steno Local Signing", made once by `Scripts/make-signing-identity.sh` and kept in the login keychain (private key usable by `codesign` only); without it, it signs ad-hoc and warns.
The designated requirement is now `identifier "dev.steno.Steno" and certificate leaf = H"1072b15f..."` instead of the binary's hash, so a rebuild no longer drops Accessibility or Screen Recording.
Verified: after one grant, two rebuilds with different binaries (CDHash `8c8b400d`, `31f07437`, `929e04ae`) each launched still watching, and a separate probe app signed with the same certificate read both Accessibility and Screen Recording as granted.
On another Mac, run the script once and grant both permissions once.

## Recently shipped: recording row in the Notes list

`label-live-recording-row` (archived): the transcript of the meeting being recorded showed in the list as an ordinary meeting, titled with its file's meeting id and offering Summarize, and summarizing it wrote a partial note (seen 2026-10-27).
Its row now reads Recording, with the live session's title and a red dot like the capture capsule, and offers no summarize action from the row, context menu, Return, or VoiceOver; Quick Look and Reveal stay.
The No summary figure and filter leave it out, and the summarizer refuses it from every trigger (including launch backfill), logging a skip.
The `notes-recording` snapshot reproduced the bug and shows the fix.

## Recently shipped: WebEx captions by screen text

`fix-webex-caption-capture` (archived): WebEx 46.9 and 46.10 draw captions into the bottom of the meeting window with no Accessibility text; the only AX sign is a small window holding the caption Close and options buttons.
Steno now reads the meeting window's bottom fifth with ScreenCaptureKit and Vision when that window is present and no AX reader finds captions, skips the free-form overlay reader there (it only ever matched chat and info rows), and never reads chat cells (both the 46.9 and 46.10 hint spellings).
One person keeps one name across OCR misreads: on NoteBuddy's capture of the 2026-10-23 call that cuts 34 spellings of six people to 16, the rest single misreads.
The branch's 10-23 revision was never run live (the 10-28 install was the redesign without it), so it was cherry-picked onto `main` (the WebEx calls on 11-13 and 11-20 captured only chat with `main`'s old reader).
The earlier 10-09 attempt, reverted by `1ed8306`, stays in history at `4b33995`.

## Recently shipped: audit cleanup

The 2026-11-21 audit (`docs/improvements.md`, one Status per finding) is closed except B8.
Group A (16 items, merged as `c7a44f1`): unreferenced symbols and test-only accessors removed, onboarding state written atomically, stale comments corrected, and every spec Purpose written.
Group B, with owner decisions recorded per row:
- Three archived OpenSpec changes: `remove-provider-display-name` (the unused host-derived name is gone; the spec names the picker label), `add-prompt-duration` (the request header carries `Duration:`), and `pass-kiro-prompt-on-stdin` (a prompt over the 1 MiB `ARG_MAX` failed with `E2BIG`; kiro-cli now reads it from stdin, checked live).
- Small fixes: a 15 second kiro-cli model list timeout, app model tests isolated from the real `~/.steno`, and the Notes index read moved off the main actor.
- Removed: `isSetupNeeded`, `MeetingObservation.transcriptText`, the two session seeds, and the `stash/webex-caption-capture` pointer (its work is in `main`'s history at `4b33995`).
- Kept by decision: the OpenAI-compatible provider, `summariesDirectoryPath`, the structured summary path, CI, and the four tool folders.
- `openspec/config.yaml` has the stack and style rules.
- `run-kiro-cli-directly`: the toolbox `kiro-cli` shim ran every summary inside `aim sandbox`, which added a `creds-agent` MCP server to Steno's tool-less agent and saved a `.bak` per run, and 128 of 132 summaries called a tool (mostly loading the `notebuddy-writer` skill). Steno now runs the executable behind the shim, the agent denies file reads, and the prompt forbids tools; a live run made no tool call and no `.bak`. The 128 Steno and 411 `~/.kiro/agents/` backups are zipped in `~/.steno/kiro-bak-backup-2026-11-22/` and removed.

Blocked: B8, the Zoom "Time remaining" reset rule, needs live timer readings; its proposal and design are staged in `docs/zoom-time-remaining/`.
The suite is 451 tests at the audit's close.

## Recently shipped: UI redesign

`ui-redesign` (archived): a visual and interaction redesign of every surface, built on `feat/ui-redesign` on 2026-10-28 and in daily use since.
The sidebar is a Library (All Meetings, This Week, This Month, with counts) with a Settings button in a footer bar; Settings is a page in the main window with General, AI Provider, and Advanced sections; capture status is a capsule in the toolbar; rows have a date tile, one trailing control, Quick Look for the transcript, and every action in the context menu; a stats strip sits above the list, and its No summary figure filters the list.
Plan, owner decisions, and changelog are in `docs/ui-redesign/`; screenshots of every surface, before and after, are in `docs/ui-redesign/screenshots/`.
Writing the spec delta found that the provider banner's Open Settings (a `SettingsLink`) did nothing, because Steno has no Settings scene; it now opens the AI Provider section.
Not confirmed item by item: active-window colors, popovers, Quick Look, Grant Access opening the Accessibility pane, and no focused field when Settings opens.
The Zoom speaker fix is confirmed: every Zoom caption line from 2026-11-02 to 2026-11-20 has a speaker.

## Recently shipped: Zoom screen-share split and caption speakers

`fix-zoom-share-title-split` (archived): a Zoom screen share split one call into many transcripts, summaries, and notifications; one 2026-10-27 `FS SBR` call became 24 pieces, and three 2026-10-26 meetings split the same way.
The title reader returned Zoom's share-view tab (`Kyla Wisniewski's screen, selected`) or the topic depending on window order, and each flip was a title switch; caption silence during document reads split nothing.
`TitleHygiene` now cleans `<name>'s screen`, with or without `, selected`, to the fallback, so a share can neither title nor split a meeting.
The 37 split transcripts were merged into 4 and re-summarized; the originals and their 37 notes are in `~/.steno/split-repair-backup-2026-10-27/`.

`fix-zoom-caption-speaker` (archived): Zoom 7.2.2 (installed 2026-09-23) moved the caption speaker from an `AXImage` to the cell's first `AXStaticText`, so from 2026-09-25 on almost no Zoom line had a speaker.
The reader takes the first static text as the speaker when a cell has no image and more than one text; the last text stays the caption.

Not yet field-confirmed: a Zoom call with a screen share on the installed build (expect one transcript, titled with the topic). Speaker lines are confirmed (see the UI redesign entry).

## Recently shipped: kiro-cli v3

`fix-kiro-cli-v3` (archived): kiro-cli 2.29.1 under `chat.agentEngine = v3` cannot resolve its default agent in a non-interactive run and exits 4, so every summary failed from 2026-10-12 09:30.
Steno now runs `--agent steno-summarizer`, a tool-less workspace agent it writes into `~/.steno/.kiro-cwd/.kiro/agents/` whenever the file differs; it works under v2 and v3.
Verified live from the installed app: three 2026-10-12 Zoom meetings summarized.
That shim note is superseded: `run-kiro-cli-directly` (2026-11-22) runs the kiro-cli executable behind the toolbox shim, so `aim sandbox` no longer edits Steno's agent (see the audit cleanup entry).
An opt-in live test: `STENO_LIVE_KIRO_TRANSCRIPT=<path> Scripts/swift.sh test --filter KiroCLIProviderLiveTests`.

WebEx speech capture was broken at the time (captions in WebEx 46.9 have no AX element; the two 2026-10-09 lines were chat); see the WebEx screen-text entry above.
A first attempt (OCR fallback, chat exclusion, attribute diagnostic, `AXManualAccessibility` probe) was reverted from `main` by `1ed8306`; it stays in `main`'s history at `4b33995`.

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

- Zoom connected-time reset is inert on this paid account. Zoom shows `Time remaining, H:MM:SS` counting down to the meeting's own end (three reads of the 2026-10-27 morning call, 17:02Z, 17:48Z, 20:27Z, all add up to 2026-10-29 19:30Z; the afternoon call read `50:49`). `parseConnectedElapsed` assumes the free plan's 40-minute cap, so any value above 40:00 parses to 0 and no reset fires. Today the title and meeting id still split back-to-back meetings when they differ. The proposal and design are in `docs/zoom-time-remaining/`, blocked on the live readings listed in its design.
- `SummaryStore.index` reads every note on each Notes refresh, off the main actor since B19. Not cached, by decision (2026-11-22): 243 notes take 73 ms, and a cache would have to track vault switches and notes edited in Obsidian.
- The AX tree walk still runs synchronously on the main actor each poll. Measured with no meeting: 0.8 percent of the main thread. Moving it off the main actor waits on a reading from a live meeting (`Scripts/measure-poll.sh`); a WebEx meeting tree is about 840 nodes and an AX read on this Mac takes 0.2 to 1.1 ms, so a meeting poll could block the main thread for 0.2 to 0.9 seconds.

## History

Capture, summarization, notes browsing, onboarding, and settings are all shipped and
archived (see `openspec/changes/archive/` and `CHANGELOG.md`). The full suite is 295
tests. The one outstanding manual checkpoint from `capture-meetings` (a live-meeting end
to end check) is a runtime verification, not code work.
