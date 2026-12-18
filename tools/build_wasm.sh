#!/bin/sh
# Build obj/wasm/ufo_sim.wasm using the shared AdaWebPack toolchain (D-006, D-016, D-027).
# Never downloads any toolchain; stops with a clear message if ADAWEBPACK or WASM_LD is missing.
set -eu
cd "$(dirname "$0")/.."

AWP=${ADAWEBPACK:-$HOME/toolchains/adawebpack-24}
GCC="$AWP/adawebpack/bin/llvm-gcc"
RTS="$AWP/adawebpack/lib/rts-native"
LIBGNAT="$RTS/adalib/libgnat.a"
LD=${WASM_LD:-/workspace/bin/wasm-ld}

[ -x "$GCC" ] || { echo "build_wasm: AdaWebPack llvm-gcc not found at $GCC (set ADAWEBPACK)" >&2; exit 1; }
[ -f "$LIBGNAT" ] || { echo "build_wasm: AdaWebPack libgnat.a not found at $LIBGNAT" >&2; exit 1; }
[ -x "$LD" ] || { echo "build_wasm: wasm-ld not found at $LD (set WASM_LD)" >&2; exit 1; }

OUT=obj/wasm
OBJ="$OUT/obj"
RTSOBJ="$OUT/rtsobj"
rm -rf "$OBJ" "$RTSOBJ"
mkdir -p "$OBJ" "$RTSOBJ"

FLAGS="--target=wasm32 --RTS=$RTS -gnat2022 -gnatp -gnatwa -gnatwe -O2 -Ibase -Ikern -Ihost"

# Compile all Ada units (spec-only units and bodies).
for f in base/*.adb kern/*.adb host/*.adb; do
  base_name=$(basename "$f" .adb)
  "$GCC" -c $FLAGS "$f" -o "$OBJ/$base_name.o"
done

# Spec-only packages that have no .adb (e.g. ufo_base.ads, ufo_kern.ads, ufo_kern-worlds.ads).
for f in base/*.ads kern/*.ads host/*.ads; do
  adb="${f%.ads}.adb"
  if [ ! -f "$adb" ]; then
    base_name=$(basename "$f" .ads)
    "$GCC" -c $FLAGS "$f" -o "$OBJ/$base_name.o"
  fi
done

# Extract memcpy/memmove/memset/memcmp runtime objects from libgnat.a (D-006).
(cd "$RTSOBJ" && ar x "$LIBGNAT" s-memcop.o s-memmov.o s-memset.o s-memcom.o s-memtyp.o)

# Generate explicit --export= list from External_Name attributes in host/ufo_host.ads (D-006).
EXPORTS=$(grep -o -E 'External_Name => "ufo_[a-z0-9_]+"' host/ufo_host.ads | sed 's/External_Name => "//;s/"$//' | sort -u)
[ -n "$EXPORTS" ] || { echo "build_wasm: no exports found in host/ufo_host.ads" >&2; exit 1; }
EXPORT_FLAGS=""
for sym in $EXPORTS; do
  EXPORT_FLAGS="$EXPORT_FLAGS --export=$sym"
done

"$LD" \
  --no-entry \
  --allow-undefined \
  --strip-all \
  -z stack-size=1048576 \
  --initial-memory=16777216 \
  $EXPORT_FLAGS \
  "$OBJ"/*.o "$RTSOBJ"/*.o \
  -o "$OUT/ufo_sim.wasm"

ls -lh "$OUT/ufo_sim.wasm"
