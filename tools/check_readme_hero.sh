#!/bin/sh
# README picture check: build the generator, write the picture again and compare it byte for byte
# with the committed docs/img/readme-hero.svg, and check that the README shows it.
# Usage (from run-tests.sh): sh tools/check_readme_hero.sh <gnatmake>. Build output goes to obj/hero.
set -eu
cd "$(dirname "$0")/.."
GM=$1
D=obj/hero
mkdir -p "$D"
"$GM" -q -gnat2022 -gnata -gnatwa -gnatwe -O1 -D "$D" tools/readme_hero.adb -o "$D/readme_hero" -bargs -static -largs -static
"$D/readme_hero" "$D/readme-hero.svg" > "$D/readme-hero.log"
cmp -s "$D/readme-hero.svg" docs/img/readme-hero.svg || {
  diff docs/img/readme-hero.svg "$D/readme-hero.svg" | head -20 >&2
  echo "readme picture: generated SVG differs from docs/img/readme-hero.svg" >&2; exit 1; }
grep -q -F '(docs/img/readme-hero.svg)' README.md || { echo "readme picture: README.md does not show docs/img/readme-hero.svg" >&2; exit 1; }
echo "readme picture ok: generator output matches docs/img/readme-hero.svg"
