## Why

Steno exists to turn live meetings into notes, but today it is only a shell with no input. This change delivers the first half of the pipeline: detecting an active meeting in a supported app and capturing its live transcript text through the macOS Accessibility API, then writing one raw transcript file per meeting. Everything downstream (preprocessing, summarization, notes) depends on this capture stage producing clean, findable transcript files.

## What Changes

- Detect an active meeting in Zoom, Cisco WebEx, or Slack by inspecting running applications and their Accessibility trees, and identify which platform it belongs to.
- Capture the meeting's live caption/transcript text (text, not audio) on a debounced polling interval, appending only newly appeared lines so nothing is duplicated.
- Manage capture sessions: start when a meeting becomes active, end when it stops, and treat a brief leave-then-rejoin of the same meeting as one continuous session.
- Write one plain-text transcript file per session to a dedicated capture directory, using a sortable, self-describing filename.
- Request the macOS Accessibility permission and guide the user to grant it; block capture until it is granted.
- Replace the Record surface placeholder with real capture status: permission state, active meeting title and platform, elapsed time, and a manual Stop control.
- Package Steno as a proper `.app` bundle with a stable identity so the Accessibility permission grant persists across normal use.

## Capabilities

### New Capabilities
- `meeting-capture`: the ability to detect an active meeting in a supported app, capture its live transcript text via Accessibility, manage the capture session lifecycle, and write a raw transcript file per session.

### Modified Capabilities
- `app-shell`: the Record surface stops showing a generic placeholder; its behavior is now defined by `meeting-capture`. The placeholder requirement is scoped to the still-unbuilt Notes and Settings surfaces.

## Impact

- New capture code in `StenoCore` (a `Capture` area), with an AX I/O boundary (a `MeetingSource` protocol) so session, diffing, filename, and title logic stay unit testable while the Accessibility traversal sits behind a swappable implementation.
- Adds use of `ApplicationServices` / `AXUIElement` and AppKit; requires the Accessibility (TCC) permission at runtime.
- Introduces app bundling and signing to the build (a bare `swift build` executable cannot hold a stable Accessibility grant).
- Writes transcript files locally to a capture directory (default under Application Support). No network access; meeting content stays on the machine.
- Modifies the Record surface UI. No external package dependencies.
- Precondition: the user must enable the meeting application's own live captions/transcript, since Steno reads that on-screen text rather than recording audio.
