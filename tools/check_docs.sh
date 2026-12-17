#!/bin/sh
# Documentation and licence checks. Run from the repo root (run-tests.sh and tools/gates.sh call it).
set -eu
cd "$(dirname "$0")/.."
bad=0
fail() { echo "docs check failed: $1" >&2; bad=1; }

# Counts named in the README must match the code: kernel tests (Start calls) and contracts (INV comments).
actual=$(grep -c '^ *Start ("' tests/kern_tests.adb)
for n in $(grep -o -E '[0-9]+ kernel tests' README.md | grep -o -E '^[0-9]+'); do
  [ "$n" = "$actual" ] || fail "README names $n kernel tests, tests/kern_tests.adb has $actual"
done
actual=$(cat kern/*.ads | grep -c -E '^ *-- INV: ')
for n in $(grep -o -E '[0-9]+ contracts' README.md | grep -o -E '^[0-9]+'); do
  [ "$n" = "$actual" ] || fail "README names $n contracts, kern/ has $actual"
done

# Licence: MIT in LICENSE and in the README (studio rule), nothing else.
[ "$(head -1 LICENSE)" = "MIT License" ] || fail "LICENSE does not start with MIT License"
if grep -q -i 'apache' LICENSE; then fail "LICENSE mentions the Apache licence"; fi
grep -q 'MIT' README.md || fail "README does not name the MIT licence"

# Names: no aircraft designator and no name of an outside video or programme in any tracked file.
# The generic pattern is in this file; the list of specific names stays outside the repo
# (UFO_DENYLIST, default /workspace/cc/ufo-system-ada-spark-private/denylist.txt). If that file
# is absent, only the generic pattern runs and the script says so.
if git grep -n -E '[A-Z]/[A-Z]-[0-9][0-9]' -- . ':!tools/check_docs.sh' >/dev/null 2>&1; then
  git grep -n -E '[A-Z]/[A-Z]-[0-9][0-9]' -- . ':!tools/check_docs.sh' >&2
  fail "an aircraft designator appears in a tracked file"
fi
DENY=$(printenv UFO_DENYLIST || echo /workspace/cc/ufo-system-ada-spark-private/denylist.txt)
if [ -f "$DENY" ]; then
  if git grep -n -F -f "$DENY" -- . ':!tools/check_docs.sh' >&2; then fail "a denied name appears in a tracked file"; fi
else
  echo "note: private deny-list not found, only the generic name pattern was checked" >&2
fi

# Required documents; no line-number links (#L...) in any markdown file.
for f in CONTRIBUTING.md docs/kern-vertraege.md docs/GLOSSARY.md docs/REFERENCES.md docs/AUDIT-legacy.md docs/PLAN-flight-sim.md; do
  [ -f "$f" ] || fail "missing $f"
done
if git grep -n -E '#L[0-9]' -- '*.md' >&2; then fail "a markdown file links to a line number (#L...)"; fi
# The references file lists links only for the two cited papers and bundles no document.
if git ls-files | grep -q -i -E '\.(pdf|docx?)$'; then fail "a PDF or Word file is tracked; the reference papers must not be bundled"; fi

[ "$bad" = 0 ] || exit 1
echo "docs ok"
