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


# Verify M5 WASM exports: ufo_music_freq and ufo_build_cockpit run cleanly without traps.
node -e '
const fs = require("fs");
const bytes = fs.readFileSync("obj/wasm/ufo_sim.wasm");
let mem = null;
WebAssembly.instantiate(bytes, {
  env: {
    ufo_js_trap(ptr, line) {
      let f = "unknown";
      if (mem && ptr > 0) {
        const u8 = new Uint8Array(mem.buffer, ptr, 128);
        const end = u8.indexOf(0);
        f = new TextDecoder("utf-8").decode(u8.subarray(0, end >= 0 ? end : 128));
      }
      console.error("wasm trap: " + f + ":" + line);
      process.exit(1);
    }
  }
}).then(({ instance }) => {
  const e = instance.exports;
  mem = e.memory;
  if (e.ufo_init(2026, 0, 1, 0, 0, 0, 0, 0) !== 0) process.exit(1);
  const freq = e.ufo_music_freq(0, 0);
  if (freq < 220) { console.error("bad music freq: " + freq); process.exit(1); }
  for (let frame = 0; frame < 5; frame++) {
    const cnt = e.ufo_build_cockpit(1, 50, frame % 2, frame, 12);
    if (cnt < 100) { console.error("bad cockpit count: " + cnt); process.exit(1); }
    e.ufo_tick(1);
  }
  console.log("wasm cockpit & music ok");
}).catch((err) => { console.error(err); process.exit(1); });
'

# Verify single-file web/index.html and sibling web/version.txt if built.
if [ -f web/index.html ] || [ -f web/version.txt ]; then
  [ -f web/index.html ] && [ -f web/version.txt ] || {
    echo "wasm check failed: web/index.html and web/version.txt must exist together" >&2
    exit 1
  }
  STAMP=$(head -1 web/version.txt)
  [ -n "$STAMP" ] || { echo "wasm check failed: web/version.txt is empty" >&2; exit 1; }
  node -e '
const fs = require("fs");
const html = fs.readFileSync("web/index.html", "utf8");
const stamp = process.argv[1];
const wasm = fs.readFileSync("obj/wasm/ufo_sim.wasm");
if (!html.includes(stamp)) { console.error("stamp mismatch in web/index.html"); process.exit(1); }
const m = html.match(/const WASM_BASE64 = "([A-Za-z0-9+/=]+)";/);
if (!m) { console.error("WASM_BASE64 not found in web/index.html"); process.exit(1); }
const embedded = Buffer.from(m[1], "base64");
if (!embedded.equals(wasm)) { console.error("embedded wasm differs from obj/wasm/ufo_sim.wasm"); process.exit(1); }
for (const req of ["en-GB", "\"de\"", "\"es\"", "\"fr\"", "poncelet-report", "prefers-reduced-motion", "ufo_js_trap", "webgl2", "ufo_build_cockpit", "ufo_music_freq"]) {
  if (!html.includes(req)) { console.error("missing required marker in web/index.html: " + req); process.exit(1); }
}
console.log("web page ok: stamp, 4 languages, F9 report, reduced motion, and embedded wasm verified");
' "$STAMP"
fi
node tests/web_ui_check.mjs
