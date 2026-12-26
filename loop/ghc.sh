#!/bin/sh
# usage: ghc.sh OUTDIR MODULE EFFORT INCLUDE..
#
# Compiles MODULE, which has `claims`, and runs them. KIT and GHC_TREE are as in
# place.py.
#
# The prototype and the printed module are compiled at -O0, since at -O1 the
# order of evaluation can differ. Only Tries.hs and Say.hs, which make the
# arguments and count the tries, are compiled at -O1.
out=$1; m=$2; e=$3; shift 3; mkdir -p "$out"; rm -rf "$out/o"; i=$(printf ':%s' "$@"); here=$(cd "$(dirname "$0")" && pwd); on=${KIT:-$here/..}/checked/on
printf 'module Main where\nimport RunClaims\nimport %s\nmain :: IO ()\nmain = runClaims %s claims\n' "$m" "$e" > "$out/Main.hs"
ghc() { "$on" "${GHC_TREE:-$here/../../ghc}/_build/stage1/bin/ghc" -XGHC2024 -XMultiWayIf -package-env - -clear-package-db -global-package-db ${GHC_WARN:--w} "-i$out$i:$here/haskell" -tmpdir "$out" -outputdir "$out/o" "$@" >> "$out/ghc.log" 2>&1 || { grep -v '^\[' "$out/ghc.log" | head -${LINES_:-40}; exit 1; }; }
: > "$out/ghc.log"; ghc -O1 -no-link Tries Say; ghc -O0 -fignore-optim-changes "$out/Main.hs" -o "$out/run"
"$on" -t 60 "$out/run"
