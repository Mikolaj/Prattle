#!/bin/bash
# usage: rattle/test.sh PROGRAM..
#
# Runs the executable that prove.sh left in WORK for each PROGRAM, beside the
# prototype compiled by GHC. The theorem covers what these tests compare; they
# test what the theorem depends on, and what it does not say.
#
# - same: output and exit status, on the edge cases of tests/PROGRAM/Inputs.hs
# and on TESTS inputs that QuickCheck draws, by default 5000, with SEED, by
# default 205
# - properties: those that the customer wrote, checked/properties/, with the
# executable instead of the Haskell module
# - ends: the edge cases of the shell, by tests/ends.py: a full disk, a reader
# that has gone, little memory
#
# The exit status is 1 if one of them does not give the expected result.
. "$(dirname "$0")/compiler.sh"; work=${WORK:-$MADE/rattle-work}; bad=0; [ $# != 0 ] || { sed -n 2,16p "$0"; exit 2; }
G=${GHC_TREE:-$kit/../ghc}/_build/stage1/bin/ghc
one() {
  p=$1 W=$work/$1 T=$work/$1/tests; exe=$W/$p.proved; read -r tree ours <<< "$(awk -v p="$p" 'p == $NF' "$here/programs.list")"; read -r _ m _ <<< "$(grep "^$tree " "$kit/checked/proofs.list")"
  # an executable made from older texts says nothing about the current ones
  x=$({ cmp "$here/crates/$p/main.rt" "$W/crates/program/src/main.rt"; for c in $ours; do diff -rq "$here/crates/$c" "$W/crates/$c"; done; "$kit/checked/from.sh" compare "$W/tree/from.program" "$W/tree" "$kit/checked/programs/$m.hs"; } 2>&1)
  [ -f "$exe" ] && [ -z "$x" ] || { echo "$p: there is no executable made from the current texts: first run rattle/prove.sh $p. ${x:0:200}"; return 1; }
  failed=$(sed -n '/ensures/s/.*ExitsWith \([0-9]*\) .*/\1/p' "$here/crates/$p/main.rt"); mkdir -p "$T/in"; export RATTLE_BINARY=$exe; ok=0
  for f in Same Main StandIn; do sed "s/MODULE/$m/g; s/FAILED/$failed/g" "$here/tests/$f.hs" > "$T/$f.hs"; done; mv "$T/StandIn.hs" "$T/in/$m.hs"; cp "$here/tests/Rattle.hs" "$T/in/"
  for f in Main Same; do "$kit/checked/on" "$G" -v0 -O1 -XGHC2024 -package-env - -package-db "$("$kit/checked/properties/db.sh" "$G")" -package QuickCheck -package bytestring -package process -i"$here/tests/$p:$here/tests:$kit/checked/programs" -outputdir "$T/o.$f" -o "$T/$f" "$T/$f.hs" || return 1; done
  echo "== $p: same"; "$kit/checked/on" -t 900 "$T/Same" "${TESTS:-5000}" "${SEED:-205}" || ok=1
  echo "== $p: properties"; "$kit/checked/properties/test.sh" "$T" "${m}Props" "$T/in" && "$kit/checked/on" -t 900 "$T/${m}Props" "${SEED:-205}" 300 20 || ok=1
  echo "== $p: ends"; "$T/Same" long 200 > "$T/small" && "$T/Same" long 600000 > "$T/long" && "$kit/checked/on" -t 900 python3 -I "$here/tests/ends.py" "$failed" "$exe" "$T/Main" "$T/small" "$T/long" || ok=1
  echo "$p: $([ $ok = 0 ] && echo "all as it should be" || echo "NOT ALL as it should be")"; return $ok; }
for p; do one "$p" || bad=1; done; exit $bad
