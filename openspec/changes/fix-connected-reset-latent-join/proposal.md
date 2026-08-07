## Why

Two back-to-back Zoom meetings (a 1:1, then a group meeting) merged into one transcript, even
though the connected-time reset added in split-back-to-back-meetings exists to split exactly
this case. Both meetings were untitled with empty ids, so the only available split signal was
the connected-time reset.

The reset did not fire because harden-meeting-boundary tightened it to require the new meeting's
first readable connected value be near zero (<= 30s) AND the prior value be substantial
(>= 120s). In practice a new meeting's first readable connected value is rarely near zero: the
join animation, the timer's render delay, and the poll interval push it up to tens of seconds or
a couple of minutes, and a screen share can hide the timer for the first stretch so the first
readable value is already well past 30s. The near-zero ceiling therefore silently blocked the
split.

The near-zero ceiling was added to guard against a hypothetical mid-meeting reconnect that dips
the counter to a middling value. That scenario is not physical: the elapsed-since-join timer
only decreases on a genuine reset (a new join), climbs otherwise, and returns nil (not a low
value) when momentarily unreadable, and the coordinator refuses to overwrite the last value with
nil, so there are no spurious dips to guard against. The ceiling defended a fiction and broke
the real, common back-to-back case.

## What Changes

- Replace the near-zero reset ceiling with a large-drop rule: infer a new join when the
  connected-time elapsed value drops by a large amount (default 60s) from a substantial prior
  value (default 120s), regardless of the exact new value. This restores reliable back-to-back
  splitting while still ignoring parse jitter and early-meeting dips.
- A genuine mid-meeting network reconnect keeps the timer counting from the original join (it
  does not reset), so it is normal advancement and does not split. A hard reconnect that fully
  resets the timer to zero is rare and indistinguishable from a rejoin by the timer alone; the
  chosen trade-off favors splitting two real meetings (common) over never splitting a reconnect
  (rare).

## Impact

- Affected specs: `meeting-capture` (modify the session-lifecycle requirement so the
  connected-time reset is defined as a large drop from a substantial prior value, not a
  near-zero landing).
- Affected code: `SessionCoordinator` (`connectedResetDrop` replaces `connectedResetFloor`; the
  reset predicate becomes `last >= minPrior && (last - now) > drop`). No change to persisted data
  or the summarizer.
