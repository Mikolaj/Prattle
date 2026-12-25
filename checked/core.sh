#!/bin/sh
# usage: core.sh DIR FILE.hs
#
# Prints the Core of FILE.hs and of the modules that it imports to the new
# folder DIR/build, with the printer in MADE.
here=$(cd "$(dirname "$0")" && pwd); file=$(realpath "$2"); mkdir -p "$1/build"; dir=$(cd "$1" && pwd); m=$(basename "$file" .hs); made=$(cd "${MADE:-$here/../made}" && pwd)
rm -f "$dir"/build/*.core "$dir"/build/*.types "$dir"/build/*.fields
(cd "$(dirname "$file")" && "$here"/on "${GHC_TREE:-$here/../../ghc}/_build/stage1/bin/ghc" -XGHC2024 -package-env - -XMultiWayIf $FLAGS -O0 -w -no-link -fforce-recomp \
  "-fplugin-library=$made/plugin/print-core.so;print-core;PrintCore;[\"$dir/build\"]" -outputdir "$dir/build" "$m.hs") > "$dir/build/$m.log" 2>&1 \
  || { head -30 "$dir/build/$m.log"; exit 1; }
