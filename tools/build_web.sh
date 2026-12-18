#!/bin/sh
# Build the single-file web/index.html (inlined base64 wasm) and sibling web/version.txt (D-005).
# Stamp format: vMAJOR.MINOR.PATCH bYYYYMMDD-HHMM <short-sha>[+] in Europe/Berlin time.
set -eu
cd "$(dirname "$0")/.."

VER=${UFO_VERSION:-v0.6.1}
sh tools/build_wasm.sh

WASM=obj/wasm/ufo_sim.wasm
[ -f "$WASM" ] || { echo "build_web: $WASM missing" >&2; exit 1; }

SHA=$(git rev-parse --short=7 HEAD)
DIRTY=""
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  DIRTY="+"
fi
STAMP_TIME=$(TZ=Europe/Berlin date +%Y%m%d-%H%M)
STAMP="$VER b$STAMP_TIME $SHA$DIRTY"

mkdir -p web
printf '%s\n' "$STAMP" > web/version.txt

node -e '
const fs = require("fs");
const tpl = fs.readFileSync("web/template.html", "utf8");
const b64 = fs.readFileSync("obj/wasm/ufo_sim.wasm").toString("base64");
const stamp = process.argv[1];
const html = tpl.replaceAll("__BUILD_STAMP__", stamp).replace("__WASM_BASE64__", b64);
fs.writeFileSync("web/index.html", html, "utf8");
' "$STAMP"

echo "web build ok: $STAMP ($(wc -c < web/index.html) bytes)"
