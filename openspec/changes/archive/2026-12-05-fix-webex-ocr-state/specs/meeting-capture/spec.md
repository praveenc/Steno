## MODIFIED Requirements

### Requirement: Live transcript capture
While a meeting is active and Accessibility permission is granted, Steno SHALL read the meeting's live caption or transcript text from the Accessibility tree on a debounced interval and SHALL append only newly appeared text to the current session, without duplicating text already captured. Meeting-information rows the application shows in the same window (for example "Access Code: ...", "Host: ...", "Meeting number: ...") SHALL NOT be read as caption text. Messages in the meeting's chat panel SHALL NOT be read as caption text. When WebEx shows captions with no caption text exposed through Accessibility (WebEx 46.9, recognized by its button-only caption-controls window), Steno SHALL read the captions from the on-screen text of the bottom strip of the meeting window, only after the structured Accessibility caption readers have found nothing, only from that window, and only with the macOS Screen Recording permission, which Steno SHALL request at most once per launch; while that controls window is present, Steno SHALL NOT read free-form "Name: text" values from the Accessibility tree as captions. Without that permission Steno SHALL capture nothing from that window and SHALL otherwise behave as if the fallback did not exist. The screen-text fallback SHALL keep its speaker spellings and its last result per meeting, SHALL NOT add to a meeting text it read before that meeting began, and SHALL read the strip on every poll while no earlier read is still running, with at most one read running at a time.
Each poll SHALL read each Accessibility value of the meeting application at most once, SHALL NOT read beneath the application's menu bars except for a diagnostic dump, and SHALL NOT descend into an element listed as its own child or window.

#### Scenario: New caption line appears
- **WHEN** a new line of caption text appears in the meeting application
- **THEN** Steno appends exactly that line to the current session once

#### Scenario: A growing caption revised by recognition is one line
- **WHEN** a speaker's caption grows across reads and a later read re-punctuates, re-cases, or replaces some of the words an earlier read showed (for example "Woman hits yes, there we go, we hit" then "Woman hit 3 yes, there we go. We hit 3. Did we start at 3?"), both reads opening with the same word and the earlier read having at least three words, three quarters of which reappear in order at the start of the later read
- **THEN** Steno keeps one line holding the later read, stamped with the time the first read was captured, and a later, shorter read of that line adds nothing

#### Scenario: Lines with a different opening word stay separate
- **WHEN** a speaker's next caption opens with a different word from the previous one, or either has fewer than three words, or the caption carries no speaker
- **THEN** Steno appends it as its own line, even when the rest of its words match

#### Scenario: Caption element re-read unchanged
- **WHEN** Steno re-reads the caption element and its text has not changed
- **THEN** Steno appends nothing to the current session

#### Scenario: A meeting-information row is not a caption
- **WHEN** the meeting window shows a row such as "Access Code: 24820641177" and no caption text
- **THEN** Steno captures no line from that row

#### Scenario: A chat message is not a caption
- **WHEN** the WebEx meeting window shows a chat message, whether its text reads "pulled into another call" or "Peter M. O’Donnell (AWS): gtg ttys", and no caption text
- **THEN** Steno captures no line from the chat panel

#### Scenario: A WebEx 46.10 chat message is not a caption
- **WHEN** a WebEx chat message cell's description ends "Press Enter to navigate to the action buttons" (WebEx 46.10, 2026-11-20) rather than "Press Enter key to navigate to the action buttons"
- **THEN** Steno captures no line from it

#### Scenario: WebEx captions with no Accessibility text are read from the screen
- **WHEN** WebEx shows its button-only caption-controls window, no structured Accessibility caption reader finds text, and Screen Recording is granted
- **THEN** Steno recognizes the "Name: text" lines in the bottom strip of the meeting window and appends them to the session, collapsing a line that grows across reads into one line, including when the speaker's name is truncated differently between reads

#### Scenario: One speaker keeps one name across screen-text misreads
- **WHEN** screen-text reads of one person's growing caption spell the truncated name differently, for example "Ben Schiborr(He...", "Ben Schiborr (He..", or with a Cyrillic "Н" for "H"
- **THEN** Steno files every read under the first spelling it saw for that person in the current meeting, so the caption still collapses into one line

#### Scenario: Screen-text state does not carry into the next meeting
- **WHEN** a WebEx meeting read through the screen-text fallback ends and another meeting begins within seconds
- **THEN** the new meeting's speakers are named from the spellings read in the new meeting only, and no line read during the earlier meeting, including one from a screen read still running when the new meeting began, is added to the new meeting

#### Scenario: The screen-text fallback reads on every poll
- **WHEN** the screen-text fallback is in use and polls arrive about every 1.5 seconds, each up to 0.2 seconds early or late, and each read finishes before the next poll
- **THEN** every poll starts a screen read, and no two reads run at once

#### Scenario: The screen-text fallback without Screen Recording
- **WHEN** the caption-controls window is present and Screen Recording is not granted
- **THEN** Steno asks for the permission at most once per launch and captures nothing, not even a chat notification

#### Scenario: A poll reads each value once
- **WHEN** the readers of one poll walk the same meeting application tree several times
- **THEN** each attribute, child list, and window list of each element is read from the application at most once, and every reader returns what it would have returned reading the tree directly

#### Scenario: Menu bars are not read for capture
- **WHEN** a poll reads a meeting application with menu bars
- **THEN** no element beneath a menu bar is read for capture, while a diagnostic dump of the same application still records its menu items

#### Scenario: A locked screen does not multiply the walk
- **WHEN** the screen is locked and the meeting application's root lists itself as a child and as its only window
- **THEN** the readers walk the root once and the poll costs what it costs unlocked
