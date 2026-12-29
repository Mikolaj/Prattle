#!/bin/sh
# usage: ghc.sh OUTDIR MODULE EFFORT INCLUDE.. ; compiles MODULE, printed with
# --same, and runs its `comparisons` and `claims`. KIT and GHC_TREE are as in
# place.py.
#
# Everything is compiled at -O0, since at -O1 the order of evaluation can be
# different.
#
# A run that does not terminate can be stopped only where it yields, so no yield
# is omitted.
out=$1; m=$2; e=$3; shift 3; mkdir -p "$out"; rm -rf "$out/o"; i=$(printf ':%s' "$@"); here=$(cd "$(dirname "$0")" && pwd); on=${KIT:-$here/..}/checked/on
printf 'module Main where\nimport Agree\nimport RunClaims\nimport %s\nmain :: IO ()\nmain = runCompared %s comparisons >> runClaims %s claims\n' "$m" "$e" "$e" > "$out/Main.hs"
ghc() { "$on" "${GHC_TREE:-$here/../../ghc}/_build/stage1/bin/ghc" -XGHC2024 -XMultiWayIf -package-env - -clear-package-db -global-package-db ${GHC_WARN:--w} "-i$out$i:$here/haskell" -tmpdir "$out" -outputdir "$out/o" "$@" >> "$out/ghc.log" 2>&1 || { grep -v '^\[' "$out/ghc.log" | head -${LINES_:-40}; exit 1; }; }
: > "$out/ghc.log"; ghc -O0 -dynamic -fno-omit-yields "$out/Main.hs" -o "$out/run"
# nothing runs it again
"$on" -t 60 "$out/run"; code=$?; rm -f "$out/run"; exit $code
