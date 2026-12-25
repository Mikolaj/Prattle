#!/bin/sh
# usage: checked/handtest.sh ; puts each hand file NAME.hand of tests/hand/
# into NAME.print and compares the result with NAME.out. The tests of Hand in
# tests/Tools.hs run the same code on the machine and in GHC, so they cannot
# tell whether the result is right.
kit=$(cd "$(dirname "$0")" && pwd); made=$(cd "${MADE:-$kit/../made}" && pwd); bad=0; n=0
for f in "$kit"/tests/hand/*.hand; do b=${f%.hand}; n=$((n + 1)); "$kit/on" "$made/tools/hand" put "$f" "$b.print" "$made/tmp/hand.out" && cmp -s "$made/tmp/hand.out" "$b.out" || { echo "$(basename "$b"): DIFFERENT"; diff "$made/tmp/hand.out" "$b.out"; bad=$((bad + 1)); }; done
echo "$n hand files, $bad put wrongly"; [ $bad = 0 ]
