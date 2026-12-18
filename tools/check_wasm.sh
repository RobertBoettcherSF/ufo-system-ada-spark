#!/bin/sh
# Compare native and WASM state hashes on all four golden CLI runs and their
# mid-run save/load split twins, plus the exported flight record.
set -eu
cd "$(dirname "$0")/.."

[ -x tools/build_wasm.sh ] || { echo "wasm check failed: tools/build_wasm.sh missing" >&2; exit 1; }
sh tools/build_wasm.sh

WASM=obj/wasm/ufo_sim.wasm
[ -f "$WASM" ] || { echo "wasm check failed: $WASM not built" >&2; exit 1; }
command -v node >/dev/null 2>&1 || { echo "wasm check failed: node not found" >&2; exit 1; }

# Ensure native ufo_cli output exists for direct native-vs-WASM comparison.
GM=$(printenv GNATMAKE || echo /workspace/gnat123/bin/gnatmake)
if [ ! -x obj/native/ufo_cli ]; then
  mkdir -p obj/native
  "$GM" -q -gnat2022 -gnata -gnatwa -gnatwe -O1 -D obj/native -Ibase -Ikern -Iapp -Itests app/ufo_cli.adb -o obj/native/ufo_cli -bargs -static -largs -static
fi

mkdir -p obj/wasm/cli
for g in flight autoland flighttest formation; do
  ./obj/native/ufo_cli "tests/fixtures/cli/$g.script" > "obj/wasm/cli/$g.native.out"
  cmp -s "obj/wasm/cli/$g.native.out" "tests/fixtures/cli/$g.expect" || {
    diff "tests/fixtures/cli/$g.expect" "obj/wasm/cli/$g.native.out" >&2
    echo "wasm check failed: native $g differs from golden file" >&2
    exit 1
  }
  for s in "$g" "$g-split"; do
    node tests/wasm_cli.mjs "$WASM" "tests/fixtures/cli/$s.script" --out-dir obj/wasm/cli > "obj/wasm/cli/$s.wasm.out"
  done
  cmp -s "obj/wasm/cli/$g.wasm.out" "obj/wasm/cli/$g-split.wasm.out" || {
    diff "obj/wasm/cli/$g.wasm.out" "obj/wasm/cli/$g-split.wasm.out" >&2
    echo "wasm check failed: save/load mid-run changed wasm $g" >&2
    exit 1
  }
  cmp -s "obj/wasm/cli/$g.native.out" "obj/wasm/cli/$g.wasm.out" || {
    diff "obj/wasm/cli/$g.native.out" "obj/wasm/cli/$g.wasm.out" >&2
    echo "wasm check failed: native vs wasm hash mismatch on $g" >&2
    exit 1
  }
done

cmp -s obj/native/flighttest-1.uftr obj/wasm/cli/flighttest-1.uftr || {
  echo "wasm check failed: native vs wasm flight record export differs" >&2
  exit 1
}
cmp -s obj/wasm/cli/flighttest-1.uftr obj/wasm/cli/flighttest-split-1.uftr || {
  echo "wasm check failed: wasm save/load changed flight record export" >&2
  exit 1
}
echo "wasm hashes ok: 4 golden runs + split twins + flight record match native byte for byte"
