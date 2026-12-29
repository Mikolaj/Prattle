#!/bin/sh
# usage: checked/linktest.sh ; runs the linker, trusted/Link.hs, on the small
# inputs of LinkTest.hs.
#
# usage: checked/linktest.sh faults ; plants the faults of linkfaults.txt, one
# at a time, in a copy of Link.hs under MADE: each has to make a test fail. A
# run that ends in another way, by its limit of time or of memory, does not
# count as noticing the fault.
kit=$(cd "$(dirname "$0")/.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); w=$made/linktest; [ "$1" != faults ] || w=$w.faults; mkdir -p "$w/faulty"; bad=0  # both may run at once
run() { # FOLDER of Link.hs
  "$kit/checked/on" "${GHC_TREE:-$kit/../ghc}/_build/stage1/bin/ghc" -XGHC2024 -package-env - -w -O0 -rtsopts -v0 "-i$1:$kit/trusted:$kit/checked" -outputdir "$w/o" -o "$w/linktest" "$kit/checked/LinkTestMain.hs" || return 2
  "$kit/checked/on" -t 60 "$w/linktest" $2 +RTS -M1g; }
[ "$1" = faults ] || { run "$kit/trusted" $1; exit; }
run "$kit/trusted" > "$w/said" 2>&1 || { echo "STOP: a test fails without a fault:"; head -5 "$w/said"; exit 1; }
{ while read -r at script; do
    sed "$script" "$kit/trusted/Link.hs" > "$w/faulty/Link.hs"; n=$((n + 1))
    if cmp -s "$w/faulty/Link.hs" "$kit/trusted/Link.hs"; then echo "$at: NOT PLANTED $script"; bad=1; continue; fi
    out=$(run "$w/faulty" 2>&1); code=$?
    case $code in 0) echo "$at: NOT NOTICED $script"; bad=1;; 2) echo "$at: DOES NOT COMPILE $script"; echo "$out" | head -3; bad=1;; 1) seen=$((seen + 1));; *) echo "$at: NO ANSWER, the run ended with $code $script"; bad=1;; esac
  done; echo "$seen of $n faults noticed"; rm -f "$w/linktest"; exit $bad; } < "$kit/checked/linkfaults.txt"
