## Context

The scaffold delivered a single-process SwiftUI shell with three surfaces. This change fills the Record surface with the app's reason to exist: capturing a live meeting. Steno reads the meeting application's own on-screen live captions/transcript through the macOS Accessibility API; it does not record audio. That choice removes the microphone permission, on-device speech-to-text, and audio storage entirely, and it reuses the transcription the meeting app already produces.

The prior tool this replaces taught several concrete lessons that shape this design: Accessibility grants are fragile for unbundled binaries; meeting window titles from the AX tree are often junk (for example "Meeting, selected"); and meetings frequently drop and rejoin, which must not fragment a single note.

## Goals / Non-Goals

**Goals:**
- Detect an active meeting in Zoom, WebEx, or Slack and identify the platform.
- Capture live transcript text incrementally, without duplication, while a meeting is active.
- Produce exactly one raw transcript file per meeting session, in a findable location and format.
- Keep the session lifecycle, text diffing, filename, and title logic pure and unit tested; isolate Accessibility I/O behind a protocol.
- Give the Record surface a real capture status UI and a manual Stop control.

**Non-Goals:**
- Audio recording or speech-to-text (Steno reads the app's captions, not sound).
- Transcript preprocessing or semantic deduplication (that is `process-transcripts`).
- Summarization and provider integration (that is `summarize-transcripts`).
- Writing Obsidian notes or maintaining a vault index (that is `notes-vault`).
- Auto-enabling the meeting app's captions; the user enables them.

## Decisions

**Text capture via Accessibility, not audio.**
Steno reads the live caption/transcript text exposed in the meeting app's Accessibility tree. Rationale: no microphone permission, no speech-to-text cost or latency, no audio at rest, and it reuses the platform's own transcription. Alternative considered: capture audio and run speech-to-text, rejected for this change as heavier, more privacy sensitive, and redundant with the meeting app. It could return later as an optional source.

**Isolate Accessibility behind a `MeetingSource` protocol.**
A `MeetingSource` abstraction exposes: is a meeting active, its platform, a stable identity, a display title, and the current full transcript text. A real implementation traverses the AX tree per platform; a fake implementation drives unit tests. Rationale: AX traversal is untestable in CI, but the session lifecycle, incremental diffing, filename generation, and title hygiene are pure logic and must be tested. This keeps the risky I/O thin and swappable.

**Incremental append by diffing, on a debounced poll.**
These apps do not push caption-growth notifications, so Steno polls the caption element on a short interval (default 1 to 2 seconds) and appends only the text that is new since the last read. Rationale: robust and simple. Trade-off: a small polling cost and a risk of missing extremely fast caption turnover; accepted, since the later processing stage cannot recover text the app never left on screen.

**Session boundaries by identity plus a leave-rejoin grace window.**
A session starts when a meeting becomes active and ends when the meeting app exits, the meeting window closes, or the meeting identity changes to a different non-empty value. A leave-then-rejoin of the same meeting within a configurable grace window (default 90 seconds) continues the same session and the same file. Rationale: brief network drops or accidental leaves should not split one meeting into two notes. Alternative considered: end the session on any gap, rejected because it fragments notes.

**One transcript file per session, sortable filename.**
Each session writes a single plain-text file named `{Platform}_{meetingId}_{YYYY-MM-DD_HH-MM-SS}.txt`, where the timestamp is the session start. Files land in a capture directory, by default `~/Library/Application Support/Steno/transcripts/`. Rationale: self-describing, chronologically sortable, and trivial for the processing stage to discover. Alternative considered: a database store, rejected as premature for raw capture.

**Title hygiene: prefer a real subject, never persist junk.**
The display title prefers a meaningful subject from the AX tree and falls back to a safe default (for example "Untitled meeting") when the only available label is a generic UI string. Rationale: the prior tool surfaced junk titles; Steno guards against them at the source.

**Bundle and sign the app so the Accessibility grant persists.**
Accessibility permission (TCC) is keyed to a bundle identity and signature. A bare `swift build` executable has no stable identity, so each rebuild can drop the grant. This change adds a build step that packages `Steno.app` with an `Info.plist` (a fixed bundle identifier such as `dev.steno.Steno`) and a stable signature. Trade-off: added build complexity, and the plain `swift build` product is no longer sufficient for real capture. Signing approach is an open question below.

## Risks / Trade-offs

- Accessibility grant fragility across rebuilds. → Package with a fixed bundle id and a stable signature; document the one-time grant and the "keep a single installed bundle" practice.
- AX layouts for Zoom, WebEx, and Slack differ and change across app versions, and captions may be absent unless the user enables them. → Target caption/transcript elements defensively, degrade gracefully to "no transcript available," and document that live captions must be enabled in the meeting app.
- Polling can miss very fast caption turnover. → Tune the interval; accept the residual risk (unrecoverable downstream).
- Transcript files contain meeting content. → Stored locally only, in a user-visible directory, with no network transmission.
- WebEx and Slack caption availability via AX is less certain than Zoom's live transcript. → Confirm during implementation; scope each platform to what its AX tree actually exposes and report clearly when it exposes nothing.

## Migration Plan

No user data or prior version to migrate. The build gains a bundling/signing step; the plain `swift build` and `swift test` targets continue to work for development, but running real capture requires the bundled, signed `Steno.app`.

## Open Questions

- Signing: ad-hoc (simple, no account, but distribution friction) or Developer ID (needs an Apple developer account)? For local single-machine use, ad-hoc with a fixed bundle id may suffice.
- Capture directory: fixed under Application Support, or user-configurable (and later tied to the notes vault location)?
- Leave-rejoin grace window default: is 90 seconds right, or should it be shorter?
- Which platforms actually expose live captions through AX in the user's environment (Zoom is confirmed by the prior tool; WebEx and Slack need verification)?
