# Tasks

## 1. Reproduce (red first)

- [x] 1.1 `hasMeetingWindow` test: the "zoom floating video window" is a meeting window; the "Zoom Workplace" home window alone is not (fails against current code for the floating case).
- [x] 1.2 `SessionCoordinator` tests: a mid-meeting reconnect dip that does not reach near zero is a continuation; a reset from a small prior value is a continuation (fail against the decrease-tolerance rule).

## 2. Implement

- [x] 2.1 Recognize "zoom floating video window" in `ZoomMeetingSource.hasMeetingWindow`, excluding "Zoom Workplace".
- [x] 2.2 Replace the connected-reset decrease tolerance with a near-zero floor plus a substantial-prior minimum in `SessionCoordinator`.

## 3. Verify

- [x] 3.1 `swift build` and `swift test` green on the host; the red tests now pass and the back-to-back split still works.
- [x] 3.2 Rebuild and reinstall the bundle for the next real meeting.

## 4. Ship

- [x] 4.1 Sensitive-file check, then commit on the fix branch inside the git-ops container.
- [x] 4.2 Archive the change and update STATUS.md.
