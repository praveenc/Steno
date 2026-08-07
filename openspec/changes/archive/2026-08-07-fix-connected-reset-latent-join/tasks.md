# Tasks

## 1. Reproduce (red first)

- [x] 1.1 `SessionCoordinator` test: a back-to-back join whose first readable connected value is 90s (not near zero), following a ~58min prior value, must switch (fails against the near-zero ceiling).

## 2. Implement

- [x] 2.1 Replace the near-zero ceiling with a large-drop rule in `SessionCoordinator` (`connectedResetDrop` replacing `connectedResetFloor`; predicate `last >= minPrior && (last - now) > drop`).
- [x] 2.2 Replace the non-physical reconnect-dip test with a reconnect-keeps-counting test.

## 3. Verify

- [x] 3.1 `swift build` and `swift test` green on the host; the regression test passes and the existing back-to-back and jitter tests still hold.
- [x] 3.2 Rebuild and reinstall the bundle for the next real meeting.

## 4. Ship

- [x] 4.1 Sensitive-file check, then commit on the fix branch inside the git-ops container.
- [x] 4.2 Archive the change and update STATUS.md.
