## 1. Capture abstractions and pure logic

- [x] 1.1 Define a `MeetingSource` protocol (is a meeting active, platform, stable identity, display title, current transcript text) in `Sources/StenoCore/Capture/`
- [x] 1.2 Implement the session lifecycle (start, end, leave-rejoin grace window) as pure, testable logic
- [x] 1.3 Implement incremental transcript diffing (append only newly appeared text)
- [x] 1.4 Implement filename generation (`{Platform}_{meetingId}_{YYYY-MM-DD_HH-MM-SS}.txt`) and title hygiene (safe default over generic labels)
- [x] 1.5 Add a fake `MeetingSource` and unit tests for lifecycle, diffing, filename, and title hygiene

## 2. Accessibility integration

- [x] 2.1 Add an Accessibility permission check plus a prompt and a deep link to the Accessibility settings pane
- [x] 2.2 Implement the AX-based `MeetingSource` for Zoom
- [x] 2.3 Implement the AX-based `MeetingSource` for Cisco WebEx
- [x] 2.4 Implement the AX-based `MeetingSource` for Slack
- [x] 2.5 Wire a debounced poller: read the source, advance the session, append captured text

## 3. Transcript output

- [x] 3.1 Resolve the capture directory (default `~/Library/Application Support/Steno/transcripts/`), creating it if needed
- [x] 3.2 Implement the per-session file writer (create one file at session start, append lines in order, finalize on end)

## 4. Record surface UI

- [x] 4.1 Replace the Record placeholder with a permission-needed state (explanation plus Open Settings)
- [x] 4.2 Add the active-capture state (meeting title, platform, elapsed timer, Stop control)
- [x] 4.3 Add the idle state and wire state transitions to the capture engine

## 5. App bundling for Accessibility

- [x] 5.1 Add a build step that packages `Steno.app` with an `Info.plist` (fixed bundle id, for example `dev.steno.Steno`) and a stable signature
- [x] 5.2 Document the bundle and signing step, the one-time Accessibility grant, and the "keep a single installed bundle" practice in README and AGENTS

## 6. Validate and verify

- [x] 6.1 Run `swift build` and `swift test` (pure-logic tests pass)
- [x] 6.2 Run `openspec validate capture-meetings --strict`
- [ ] 6.3 Manual check: grant Accessibility, join a Zoom meeting with live captions on, confirm one transcript file is written and grows

## 7. Caption dedupe and capture notifications

- [x] 7.1 Carry captions through the engine as structured (speaker, text) lines
- [x] 7.2 Port caption dedupe into the accumulator (bounded-window exact-dup suppression, progressive-build collapse, reverse-containment skip) and rewrite the file from the deduplicated state
- [x] 7.3 Add a CaptureNotifying protocol with silent and system notifiers; fire on recording start and on transcript save
- [x] 7.4 Surface capture lifecycle in the Record UI (continuous-save hint plus Show in Finder while capturing, last-saved chip with reveal when idle)
