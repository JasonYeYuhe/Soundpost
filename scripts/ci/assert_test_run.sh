#!/bin/bash
# assert_test_run.sh LOG MARKER FLOOR — a test run proves something only if it says it succeeded
# AND ran at least FLOOR tests: xcodebuild prints its success marker for a run of nothing.
set -uo pipefail
LOG="$1"; MARKER="$2"; FLOOR="$3"
sed -n '/^Failing tests:/,/^$/p' "$LOG"
if ! grep -qF "** $MARKER **" "$LOG"; then
  echo "::error::No '** $MARKER **' in $LOG." >&2; exit 1
fi
EXECUTED="$(grep -Eo 'Test run with [0-9]+ tests?' "$LOG" | tail -1 | grep -Eo '[0-9]+')"
if [ -z "$EXECUTED" ]; then
  echo "::error::No 'Test run with N tests' line — this run proves nothing." >&2; exit 1
fi
echo "Executed $EXECUTED tests (floor $FLOOR)."
if [ "$EXECUTED" -lt "$FLOOR" ]; then
  echo "::error::Only $EXECUTED tests ran; the floor is $FLOOR." >&2; exit 1
fi
