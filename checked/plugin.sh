#!/bin/sh
# usage: plugin.sh OUT
#
# Compiles the printer, trusted/PrintCore.hs with checked/PrintTypes.hs and
# PrintFields.hs, into OUT/print-core.so.
kit=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd); ghc=${GHC_TREE:-$kit/../ghc}/_build/stage1/bin/ghc
"$kit"/checked/on "$ghc" -XGHC2024 -package-env - -Wall -package ghc -package bytestring -package containers -dynamic -shared -this-unit-id print-core -outputdir "$out" \
  -o "$out/print-core.so" "$kit"/checked/PrintTypes.hs "$kit"/checked/PrintFields.hs "$kit"/trusted/PrintCore.hs > "$out/plugin.log" 2>&1 || { cat "$out/plugin.log"; exit 1; }
