#!/bin/sh
# usage: make.sh WORD.. ; converts the examples of Liquid Haskell that a WORD
# names, tests them and prints a line for each; see convert.py.
#
# There are also these commands:
#
#   by-hand NAME..  tests the handwritten statements, and wrong versions of
#                   their programs; see statements.py
#   planted NAME..  tests wrong versions of programs, planted.tsv, with the
#                   properties that the rules make; see convert.py
#   suite WORD..    is for the program that runs all tests, tests/runs.list.
#                   It runs the three above, or what the words name: the file
#                   of an example up to its first dot, or a part of that;
#                   `converter` for the planted cases; the name of a
#                   handwritten statement; or a kind, such as liquid-planted
#   fetch           gets the repositories that state no license, whose text is
#                   not in originals/, into CLONES. It also has cabal, CABAL,
#                   build the packages of packages/ with HC, by default the
#                   GHC of GHC_TREE
#
# Without the repositories of `fetch` their examples have no verdict, and
# without its packages GHC refuses the examples that import vector.
#
# Needs GHC_TREE and MADE, which has what the kit's make.sh made and is written
# to. `fetch` also uses CLONES, by default MADE/clones. CPUS, MEMORY and SLOW
# are as for checked/on, and `suite` uses all of CPUS. No converted file is kept
# in the repository.
kit=$(cd "$(dirname "$0")" && pwd); export MADE="${MADE:?}" GHC_TREE="${GHC_TREE:?}"; made=$MADE/liquid; export CLONES=${CLONES:-$MADE/clones}; mkdir -p "$made/o"
if [ "$1" = fetch ]; then  # from github.com and Hackage
  tail -n +2 "$kit/sources.tsv" | while IFS="$(printf '\t')" read -r name address commit _; do
    [ -d "$kit/originals/$name" ] || [ -d "$CLONES/$name" ] || { d=$CLONES/$name.new; rm -rf "$d"; git init -q "$d" && git -C "$d" fetch -q --depth 1 "$address" "$commit" && git -C "$d" -c advice.detachedHead=false checkout -q FETCH_HEAD && mv "$d" "$CLONES/$name"; } || exit 1
  done && (cd "$kit/packages" && ${CABAL:-cabal} build -v1 --only-dependencies -w "${HC:-$GHC_TREE/_build/stage1/bin/ghc}" --builddir="$made/packages") || exit 1
  exec python3 -I "$kit/originals.py" check
fi
if [ ! "$made/translate" -nt "$kit/Translate.hs" ] || [ ! "$made/translate" -nt "$kit/Refinement.hs" ]; then
  "$kit/../checked/on" "$GHC_TREE/_build/stage1/bin/ghc" -XGHC2024 -package-env - -v0 -O1 -i"$kit" -outputdir "$made/o" -o "$made/translate" "$kit/Translate.hs" >&2 || exit 2
fi
QUICKCHECK_DB=$("$kit/../checked/properties/db.sh" "$GHC_TREE/_build/stage1/bin/ghc") || exit 2; export QUICKCHECK_DB
# the modules that all properties import are compiled once, and convert.py puts
# them where GHC looks for the modules of each program
r=$made/ready; p=$kit/../checked/properties; mkdir -p "$r"
printf '{-# LANGUAGE GHC2024 #-}\nmodule Ready where\nimport Cases ()\nimport Check ()\nimport Drawn ()\nimport Liquid ()\nimport LiquidBuffers ()\nimport LiquidElements ()\nimport LiquidSets ()\nimport Say ()\nimport Some ()\nimport Stops ()\n' > "$made/Ready.hs"
"$kit/../checked/on" "$GHC_TREE/_build/stage1/bin/ghc" -package-env - -package-db "$QUICKCHECK_DB" -v0 -O0 -fno-omit-yields -package containers -w -dynamic-too -i"$kit/noting:$kit:$p/harness:$p" -odir "$r" -hidir "$r" -dumpdir "$r" -no-link -package QuickCheck -package template-haskell "$made/Ready.hs" >&2 || exit 2
if [ "$1" = suite ]; then
  shift; [ $# -gt 0 ] || set -- all; files= planted= names= every=
  for w; do case $w in all) files=all planted=yes every=yes ;; liquid-property | liquid-program) files=all ;; liquid-planted) planted=yes every=yes ;; liquid-statement) every=yes ;; */*) files="$files $w" ;; converter) planted=yes ;; *) names="$names $w" ;; esac; done
  [ -z "$every" ] || names=' '
  # the CPUs work at the same time, and each runs its scripts one after
  # another. A module, a planted case or a statement belongs to the first CPU
  # that takes it, by making a folder of its name in TAKEN
  export TAKEN=$made/taken; rm -rf "$TAKEN"; mkdir "$TAKEN"
  each() { # CPU
    export CPUS=$1; { [ -z "$names" ] || python3 -I "$kit/statements.py" $names; } && { [ -z "$planted" ] || python3 -I "$kit/convert.py" planted; } && { [ -z "$files" ] || python3 -I "$kit/convert.py" $files; } && : > "$TAKEN/$1.ended"; }
  for c in $(echo "${CPUS:-0}" | tr , ' '); do each "$c" > "$TAKEN/$c.rows" 2> "$TAKEN/$c.log" & done; wait
  for c in $(echo "${CPUS:-0}" | tr , ' '); do cat "$TAKEN/$c.log" "$TAKEN/$c.rows"; done
  for c in $(echo "${CPUS:-0}" | tr , ' '); do [ -e "$TAKEN/$c.ended" ] || { echo "STOP: liquid/make.sh: the run on the CPU $c died"; exit 1; }; done
  echo "liquid: all requested tests have been run"; exit
fi
if [ "$1" = by-hand ]; then shift; exec python3 -I "$kit/statements.py" "$@"; fi
exec python3 -I "$kit/convert.py" "$@"
