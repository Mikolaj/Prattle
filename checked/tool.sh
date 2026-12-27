#!/bin/sh
# usage: tool.sh OUT ; compiles the kit's tools in Haskell into OUT: tool
# (Tool.hs), machine (machine/Main.hs), link (trusted/LinkFiles.hs), hand
# (HandTool.hs), says (properties/Says.hs).
kit=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$1"
# NAME MAIN.hs FOLDERS: the modules are looked for in FOLDERS. The old object
# files are deleted first: with them there, GHC may produce other bytes for the
# same source, and then all trees are rebuilt.
make() {
  rm -rf "$out/$1.o"; "$kit"/checked/on "${GHC_TREE:-$kit/../ghc}/_build/stage1/bin/ghc" -XGHC2024 -package-env - -Wall -O1 -rtsopts -with-rtsopts=-M4g -v0 -i"$3" -outputdir "$out/$1.o" -o "$out/$1" "$2"; }
out=$(cd "$1" && pwd); cd "$kit" || exit 2
make tool checked/Tool.hs trusted:checked && make machine checked/machine/Main.hs checked/machine && make link trusted/LinkFiles.hs trusted:checked && make hand checked/HandTool.hs checked && make says checked/properties/Says.hs checked/properties
