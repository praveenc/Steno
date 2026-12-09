## 1. Tests

- [x] 1.1 Engine test: Stop during a live meeting finalizes once and later polls of the same meeting start no new transcript
- [x] 1.2 Engine test: the stopped meeting gone past the grace window clears the ignore, and the meeting seen next records
- [x] 1.3 Engine test: a different meeting after Stop records at once
- [x] 1.4 Engine test: turning watching off (`stopPolling()`) does not ignore the meeting, so a later poll of it begins a fresh session
- [x] 1.5 Confirm 1.1 to 1.3 fail before the fix

## 2. Fix

- [x] 2.1 `SessionCoordinator.ignoreCurrent()` and the outcome mapping in `advance` (continued to idle; switched to started; ended to idle; both clear the ignore)
- [x] 2.2 `CaptureEngine.finishCurrentSession()` calls `ignoreCurrent()` in place of `reset()`
- [x] 2.3 `CaptureEngine.stopPolling()` resets the coordinator after it finishes the session
- [x] 2.4 Confirm the menu bar panel and the capture detail view both call `finishCurrentSession()` (one shared path, so 1.1 to 1.3 cover both)

## 3. Spec and status

- [x] 3.1 ADDED requirements in `specs/meeting-capture/spec.md`
- [x] 3.2 `openspec validate fix-stop-ignores-live-meeting --strict`
- [x] 3.3 `Scripts/swift.sh build` and `Scripts/swift.sh test` pass
- [x] 3.4 STATUS.md: remove the Stop item from Open follow-ups; note this change as active pending the owner's live check
