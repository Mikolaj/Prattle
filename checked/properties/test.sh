#!/bin/sh
# usage: checked/properties/test.sh OUT MODULE [FOLDER] ; compiles the
# properties of checked/properties/MODULE.hs with the harness, at -O0, into the
# folder OUT, as OUT/MODULE.
# GHC searches FOLDER first, for a wrong version of a program; in this case a
# property that is marked as refuted is left out, since it fails with the right
# program too.
# To run the tests: OUT/MODULE [SEED [TESTS [SECONDS]]], by default 72, 500 and
# 5.
here=$(cd "$(dirname "$0")" && pwd); kit=$(dirname "$here"); m=$2; mkdir -p "$1/$m.o"; out=$(cd "$1" && pwd)
src=${4:-$here}/$m.hs; ghc=${GHC_TREE:-$kit/../../ghc}/_build/stage1/bin/ghc
db=$("$here/db.sh" "$ghc") || exit 1
# the `containers` and the `transformers` that come with GHC, as for the
# theorems, and not another version that cabal has for QuickCheck
ids=$(for p in containers transformers; do basename "$(ls "$(dirname "$ghc")/../lib/package.conf.d/$p"-[0-9]*.conf | head -1)" .conf | sed 's/^/-package-id /'; done)
names=$(awk -v wrong=$(($# == 3)) "wrong && /^-- refuted: / {skip = 1} /^p_[A-Za-z0-9_']* ::/ {if (!skip) print \"'\" \$1} !/^--/ {skip = 0}" "$src" | paste -sd, -); [ -n "$names" ] || { echo "$m: no property"; exit 1; }
printf '{-# LANGUAGE TemplateHaskell #-}\nmodule Main (main) where\nimport %s\nimport Check\nimport Some (instancesFor)\nimport Language.Haskell.TH (Info (..), reify)\n\nconcat <$> sequence [mapM reify [%s] >>= \\is -> instancesFor [t | VarI _ t _ <- is]]\n\nmain :: IO ()\nmain = checks "%s" $(properties [%s])\n' "$m" "$names" "${m%Props}" "$names" > "$out/$m.o/Main.hs"
"$here/harness.sh" "$out/$m.o" "$ghc" "$db" "$ids" ${3:+"$3"} ${4:+"$4"}
"$kit/on" "$ghc" -XGHC2024 -package-env - -XMultiWayIf -package-db "$db" -package QuickCheck $ids -package template-haskell -O0 -w -v0 -dynamic -rtsopts -with-rtsopts=-M800m \
  -i"${4:+$4:}$out/$m.o:${3:-$here/harness}:$here/harness:$kit/programs:$kit/../trusted:$here" -odir "$out/$m.o" -hidir "$out/$m.o" -dumpdir "$out/$m.o" -o "$out/$m" "$out/$m.o/Main.hs"
