#!/bin/sh
# Native check with contracts on (-gnata). Every warning fails the build (-gnatwa -gnatwe).
# The GNAT runtime is linked statically, so the binaries run without any library path.
# Compiler: GNATMAKE=<path> ./run-tests.sh (default: gnatmake). Robert's reference is GNAT 12.3.
# One summary line per step, "smoke ok" last, the exit code is the verdict.
set -eu
cd "$(dirname "$0")"
GM=$(printenv GNATMAKE || echo gnatmake)
command -v "$GM" >/dev/null 2>&1 || { echo "gnatmake not found: $GM" >&2; exit 1; }
mkdir -p obj/native
FLAGS="-gnat2022 -gnata -gnatwa -gnatwe -O1"
build() { # build <main source> <output name>
  "$GM" -q $FLAGS -D obj/native -Ibase -Ikern -Ihost -Iapp -Itests "$1" -o "obj/native/$2" -bargs -static -largs -static
}
# Contract check tool (INV comments, contract document, tests; both directions).
build tools/inv_check.adb inv_check
./obj/native/inv_check tests/fixtures/inv/good/kern tests/fixtures/inv/good/kern-vertraege.md tests/fixtures/inv/good/tests > obj/native/inv-good.log 2>&1 || { cat obj/native/inv-good.log; echo "inv_check refused the good fixture" >&2; exit 1; }
if ./obj/native/inv_check tests/fixtures/inv/bad/kern tests/fixtures/inv/bad/kern-vertraege.md tests/fixtures/inv/bad/tests > obj/native/inv-bad.log 2>&1; then
  echo "inv_check accepted the broken fixture" >&2; exit 1
fi
sed 's/^inv: [^ ]*: //' obj/native/inv-bad.log | grep -v '^inv check failed' > obj/native/inv-bad.txt
cmp -s obj/native/inv-bad.txt tests/fixtures/inv/bad.expect || { diff tests/fixtures/inv/bad.expect obj/native/inv-bad.txt >&2; echo "inv_check messages differ from the fixture" >&2; exit 1; }
echo "inv tool ok: good fixture passes, broken fixture gives the expected 5 errors"
# Test framework verdict: a failing check must give a non-zero exit.
build tests/verdict_probe.adb verdict_probe
if ./obj/native/verdict_probe > obj/native/probe.log 2>&1; then
  cat obj/native/probe.log; echo "verdict probe: the framework exits 0 although a check failed" >&2; exit 1
fi
echo "verdict ok: a failing check gives a non-zero exit"
# Kernel and base tests, then the contract check on the real kernel.
build tests/kern_tests.adb kern_tests
./obj/native/kern_tests > obj/native/kern.log 2>&1 || { cat obj/native/kern.log; echo "kern tests FAILED" >&2; exit 1; }
tail -1 obj/native/kern.log
echo "kern ok"
build tests/host_smoke.adb host_smoke
./obj/native/host_smoke
./obj/native/inv_check kern docs/kern-vertraege.md tests
# Script runner: golden hashes (same on every compiler) and save/load in the middle of a run.
build app/ufo_cli.adb ufo_cli
# Golden runs: each <g>.script must print <g>.expect, and <g>-split.script
# (the same run saved mid-way and loaded into a fresh world) must print it too.
for g in flight autoland flighttest formation; do
  for s in $g $g-split; do
    ./obj/native/ufo_cli tests/fixtures/cli/$s.script > obj/native/$s.out 2>&1 || { cat obj/native/$s.out; echo "ufo_cli failed on $s.script" >&2; exit 1; }
  done
  cmp -s obj/native/$g.out obj/native/$g-split.out || { diff obj/native/$g.out obj/native/$g-split.out >&2; echo "save/load mid-run changed $g" >&2; exit 1; }
  cmp -s obj/native/$g.out tests/fixtures/cli/$g.expect || { diff tests/fixtures/cli/$g.expect obj/native/$g.out >&2; echo "$g differs from the golden file" >&2; exit 1; }
done
cmp -s obj/native/flighttest-1.uftr obj/native/flighttest-split-1.uftr || { echo "flight record export changed by save/load" >&2; exit 1; }
echo "cli hashes ok: 4 golden runs match, save/load mid-run keeps hashes and the export"
sh tests/cli_check.sh obj/native/ufo_cli
# README picture: the generator must reproduce the committed SVG byte for byte.
sh tools/check_readme_hero.sh "$GM"
sh tools/check_docs.sh
echo "smoke ok"
