#!/usr/bin/env bash
#
# Measure how much main-thread time Steno's capture poll takes, per meeting
# source. Run it during a meeting with captions on:
#
#   Scripts/measure-poll.sh        # samples for 30 seconds
#   Scripts/measure-poll.sh 60     # samples for 60 seconds
#
# Each poll (CaptureEngine.tick, every 1.5 s) reads the meeting app's
# Accessibility tree on the main thread. This samples the running app with
# `sample` (no rebuild, so the Accessibility and Screen Recording grants stay)
# and reports the poll's share of the main thread. A share of a few percent is
# invisible; tens of percent means the poll should move off the main thread.

set -euo pipefail

secs="${1:-30}"
pid="$(pgrep -x Steno)" || { echo "error: Steno is not running." >&2; exit 1; }
out="$(mktemp -t steno-sample)"
trap 'rm -f "$out"' EXIT

echo "Sampling Steno (pid $pid) for $secs seconds..."
sample "$pid" "$secs" -mayDie -file "$out" >/dev/null 2>&1

python3 - "$out" "$secs" <<'PY'
import re, sys
lines = open(sys.argv[1]).read().splitlines()
secs = float(sys.argv[2])
start = next(i for i, l in enumerate(lines) if "Main Thread" in l)
end = next((i for i in range(start + 1, len(lines)) if re.search(r"Thread_\d+:", lines[i])), len(lines))
block = lines[start:end]
total = int(re.search(r"(\d+) Thread_", lines[start]).group(1))

def ms(pattern):
    hits = [int(m.group(1)) for l in block
            if re.search(pattern, l) and (m := re.match(r"^[\s+!:|]*(\d+)\s", l))]
    return max(hits, default=0)

polls = max(1, int(secs / 1.5))
tick = ms(r"CaptureEngine\.tick")
print(f"Main thread: {total} samples (about 1 ms each)")
print(f"Capture poll: {tick} ms = {100 * tick / total:.1f}% of the main thread, "
      f"about {tick / polls:.0f} ms per poll over {polls} polls")
for name in ("Zoom", "Webex", "Slack"):
    v = ms(rf"{name}MeetingSource\.currentObservation")
    print(f"  {name:6s} {v:6d} ms")
v = ms(r"WebexCaptionOCR")
print(f"  WebEx OCR (main-thread part) {v} ms")
PY
