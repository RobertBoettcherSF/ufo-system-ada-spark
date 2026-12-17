#!/bin/sh
# Scripted terminal sessions: the commands go in through stdin, the output is checked.
# Usage: sh tests/cli_check.sh <path to the main binary>
set -eu
MAIN=$1
fail() { echo "cli check failed: $1" >&2; echo "$OUT" >&2; exit 1; }
session() { OUT=$(printf '%b\nquit\n' "$1" | "$MAIN" 2>&1) || fail "program exit status for: $1"; }

session 'wind 150'
echo "$OUT" | grep -q 'Wind compensated to  *150' || fail "wind 150 in the default atmosphere is accepted"
