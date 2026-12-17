#!/bin/sh
# Documentation and licence checks. Run from the repo root (run-tests.sh and tools/gates.sh call it).
set -eu
cd "$(dirname "$0")/.."
bad=0
fail() { echo "docs check failed: $1" >&2; bad=1; }

# A test count named in the README must match the registered tests.
actual=$(grep -c 'Tests.Register_Test(' tests/test_ufo_system.adb)
for n in $(grep -o -E '[0-9]+ (comprehensive )?test( cases)?' README.md | grep -o -E '^[0-9]+'); do
  [ "$n" = "$actual" ] || fail "README names $n tests, the suite registers $actual"
done

[ "$bad" = 0 ] || exit 1
echo "docs ok"
