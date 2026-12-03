## 1. Reproduce

- [x] 1.1 `SlackHuddlePropertyTests`: a fixture of the 2026-12-02 live read (channel-titled huddle window with Leave Huddle and the Transcript list, main window with the bottom bar) expects an active huddle titled `Huddle: guardrails-bedrock-content-swat` with four `Praveen Chamarthi` lines; watch it fail on current code
- [x] 1.2 Property: for generated Slack 4.53 trees (random channel, view, speakers, captions, wrapper depth, window order), a tree with a leave button is found and one without is not; watch it fail on current code
- [x] 1.3 Property: a generated caption growing by runs, polled through `readCaptions` and `TranscriptAccumulator`, yields one line per utterance with single-spaced text; watch it fail on current code

## 2. Fix

- [x] 2.1 `findHuddleWindow`: active title, then the first window with a `Leave huddle` button (case-insensitive, skipping list, outline, table, and menu bar subtrees, depth 25), then the fallback title
- [x] 2.2 `readTitle`: the old reading for an active title; else `Huddle: <name>` from a `Huddle in` or `Huddle with` static text and its next sibling in any window; else the fallback title or empty
- [x] 2.3 `parseCaptionItems` reads name and text groups, joining runs with single spaces; `readCaptions` prefers it over the flat parser, which collapses spaces
- [x] 2.4 The combined fallback runs only when the huddle window's title classifies as active or fallback
- [x] 2.4a The diagnostic moves from `readCaptions` to `currentObservation`; a test fails when reading writes the file (fault-injected)
- [x] 2.4b Overlay reader from the 18:31Z live read: fixture and properties fail before it, pass after; five fault injections caught
- [x] 2.4c `TranscriptRevisionPropertyTests`: revised growth, late revised re-reads, distinct openings, different first words, and the 23:15 huddle's polls fail before `revises` and pass after; seven fault injections caught
- [x] 2.4d An empty session's Notes row is dropped on discard: test fails before, passes after (fault-injected); the test awaits the rescan rather than sleeping
- [x] 2.5 Old layouts read unchanged: the existing Slack fixture and parser tests pass without edits
- [x] 2.6 Fault-inject 2.1 to 2.4 (revert each; drop the prune; drop the case fold; take the window title as the title; flat parser first; combined fallback in any window) and confirm a test catches each

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; `openspec validate fix-slack-huddle-detection --strict`
- [x] 3.2 No U+2014 or U+2013 in any touched file
- [x] 3.3 Install the bundle and run a huddle with captions on: the 23:15 huddle wrote `Slack_unknown_2026-12-02_23-15-03.txt`, titled `Huddle: opex4-modelhosting-moderators`, every line `Praveen Chamarthi:`; its revision duplicates led to 2.4c, and its 45 dumps replay to three lines with the fix
- [ ] 3.4 Commit by concern on `fix/slack-huddle-capture` inside the container; update `STATUS.md`
