## Context

`SessionCoordinator.advance` detects a new meeting by id change, title change, or a
connected-time reset. For untitled meetings with empty ids (common on this setup), the
connected-time reset is the only available cross-meeting boundary signal.

The reset predicate history:
- split-back-to-back-meetings (`fae1fa6`): `last - now > tolerance` (a few seconds). Any real
  drop counts. This would have split the reported meetings.
- harden-meeting-boundary (`72d3592`): `now <= floor(30) && last >= minPrior(120)`. Adds a
  near-zero ceiling on the new value. This blocked the reported split because the new meeting's
  first readable connected value was above 30s.

## Goals

- Restore reliable back-to-back splitting for untitled, empty-id meetings.
- Keep ignoring parse jitter and early-meeting dips.
- Not split a normal mid-meeting reconnect.

## Decisions

### Decision: A reset is a large drop from a substantial prior value

Predicate: `last >= connectedResetMinPrior && (last - now) > connectedResetDrop`, with defaults
`minPrior = 120s` and `drop = 60s`.

The elapsed-since-join timer is monotonic within a meeting and returns nil (never a low value)
when momentarily unreadable, so the only way it decreases is a genuine reset. Keying on the size
of the drop, rather than the absolute new value, tolerates the real range of first-readable
values after a join (tens of seconds to a couple of minutes) while a 60s threshold stays well
clear of jitter. The substantial-prior guard prevents an early-meeting dip (small values) from
splitting.

Rationale: the near-zero ceiling assumed the first observation of a new meeting lands near zero,
which is false in practice (join latency, timer render delay, screen share hiding the timer,
poll interval). A large drop is the invariant that actually distinguishes a new join.

### Decision: Do not model a reconnect dip

A mid-meeting reconnect keeps the timer counting from the original join, so it only advances,
never dips. The prior "reconnect dips to a middling value" case is not physical and is removed
from the test suite. A hard reconnect that fully resets the timer to zero is rare and cannot be
distinguished from a rejoin by the timer alone; splitting it is an acceptable trade against
merging two real meetings, which is common.

## Risks / Trade-offs

- A hard network reconnect that resets the timer to zero would split one meeting into two files.
  Mitigation: rare; and a future roster-change signal (timer-independent) can disambiguate. This
  change does not add roster detection.
- A back-to-back join where the new meeting's first readable value is already within 60s of the
  prior value would miss the reset. Mitigation: the prior value is substantial (minutes to
  hours), so the drop is enormous; this only fails if the two meetings' connected times are
  coincidentally within 60s, which cannot happen when the first ran long.

## Migration / Rollout

Pure capture-logic refinement; no data or settings migration. Rebuild and reinstall the bundle.

## Notes moved from STATUS.md (2026-12-04)

Repair done outside the code: `Zoom_unknown_2026-08-07_07-30-21.txt` was split into the 1:1 (07:30) and the group meeting (08:31) at the true boundary (the first speaker ends 08:29:40, the next starts 08:31:30).
The two parts concatenated match the original's SHA-256; the backup is in `~/.steno/merge-recovery-backup-2026-08-07/`.
