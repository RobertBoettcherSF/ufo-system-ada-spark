#!/bin/sh
# Error paths of the script runner: every bad input stops with status 1 and a clear message.
# Usage: sh tests/cli_check.sh <path to ufo_cli>
set -eu
CLI=$1
D=obj/native/cli-check
rm -rf "$D"; mkdir -p "$D"
fail() { echo "cli check failed: $1" >&2; cat "$D/out" >&2; exit 1; }
# refuses <script text> <expected message part>
refuses() {
  printf '%b\n' "$1" > "$D/s.script"
  if "$CLI" "$D/s.script" > "$D/out" 2>&1; then fail "accepted: $1"; fi
  grep -q -F "$2" "$D/out" || fail "message '$2' missing for: $1"
}
if "$CLI" > "$D/out" 2>&1; then fail "runs without a script"; fi
grep -q 'usage: ufo_cli <script>' "$D/out" || fail "usage line missing"
refuses 'run 5' 'the script must start with new'
refuses 'new 1 HHHHHH\nfly 3' 'unknown word: fly'
refuses 'new 1 EEEEEE' 'at least one slot must be occupied'
refuses 'new 1 HHHHHX' 'slot letters are H, A or E'
refuses 'new -1 HHHHHH' 'seed must be'
refuses 'new 1 HHHHHH\ncmd 0 1 jump' 'unknown command kind: jump'
refuses 'new 1 HHHHHH\ncmd 0 1 translate 1x' 'not a number: 1x'
refuses 'new 1 HHHHHH\nrun 10\nrun 5' 'run target lies in the past'
refuses 'new 1 HHHHHH\nhash 3' 'wrong number of words for hash'
# A save with a changed version byte and a cut save are refused, never converted.
printf 'new 1 HAEEEE\nrun 3\nsave %s/w.save\n' "$D" > "$D/s.script"
"$CLI" "$D/s.script" > "$D/out" 2>&1 || fail "save failed"
printf '\003' | dd of="$D/w.save" bs=1 seek=8 conv=notrunc 2>/dev/null
refuses "new 1 HHHHHH\nload $D/w.save" 'save refused: BAD_VERSION at value 2'
head -c 100 "$D/w.save" > "$D/cut.save"
refuses "new 1 HHHHHH\nload $D/cut.save" 'save has the wrong size'
# The recorder section is checked too.
printf 'new 1 HAEEEE\nrun 3\nsave %s/w.save\n' "$D" > "$D/s.script"
"$CLI" "$D/s.script" > "$D/out" 2>&1 || fail "save failed"
printf '12345678' >> "$D/w.save"
refuses "new 1 HHHHHH\nload $D/w.save" 'recorder refused: BAD_SIZE'
refuses 'new 1 HHHHHH\nexport 7 x.uftr' 'slot must be 1 .. 6'
echo "cli errors ok: 15 bad inputs refused with their message"
