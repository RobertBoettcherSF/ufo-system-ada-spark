#!/bin/sh
# Scripted terminal sessions: the commands go in through stdin, the output is checked.
# Usage: sh tests/cli_check.sh <path to the main binary>
set -eu
MAIN=$1
fail() { echo "cli check failed: $1" >&2; echo "$OUT" >&2; exit 1; }
session() { OUT=$(printf '%b\nquit\n' "$1" | "$MAIN" 2>&1) || fail "program exit status for: $1"; }

session 'wind 150'
echo "$OUT" | grep -q 'Wind compensated to  *150' || fail "wind 150 in the default atmosphere is accepted"

session 'env space 20000 0.0\nwind 150'
echo "$OUT" | grep -q 'Environment set' || fail "env space 20000 0.0 is accepted"
echo "$OUT" | grep -q 'no atmosphere' || fail "wind 150 in vacuum says there is no atmosphere"
echo "$OUT" | grep -q 'hull integrity' && fail "wind 150 in vacuum must not blame the hull"
session 'damage 60\nwind 150'
echo "$OUT" | grep -q 'hull integrity too low' || fail "wind 150 with a damaged hull names the hull"
