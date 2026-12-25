#!/bin/sh
# usage: checked/faults.sh
#
# Plants each repaired fault of the printer again, and also wrong strictness in
# cuts, in a copy of the kit under MADE, which it removes at the end, and runs
# a module of tests. Each fault has to make a test fail. The library is the one
# that was printed without a fault.
kit=$(cd "$(dirname "$0")/.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); c=$made/fault; bad=0
export GHC_TREE=$(realpath "${GHC_TREE:-$kit/../ghc}") RATTLE_TREE=$(realpath "${RATTLE_TREE:-$kit/../rattle}") ANTT=$(realpath "${ANTT:-$kit/antt-target/release/antt}")
# WHAT, a sed script, the file that it changes (default: PrintCore.hs), the test
# (default: Spelled), the lines that show the fault. If the test fails without a
# fault, its last lines are printed.
plant() {
  f=trusted/${3:-PrintCore.hs}; mkdir -p "$c/made"; cp -r "$kit/trusted" "$kit/checked" "$c/"; for x in library primitives.core tools; do ln -sfn "$made/$x" "$c/made/$x"; done
  sed -i "$2" "$c/$f"; [ "$2" = "" ] || ! cmp -s "$c/$f" "$kit/$f" || { echo "$1: not planted"; bad=1; return; }
  if [ "${3:-PrintCore.hs}" != PrintCore.hs ]; then rm -rf "$c/made/plugin"; ln -sfn "$made/plugin" "$c/made/plugin"; else rm -rf "$c/made/plugin"; MADE=$c/made "$c/checked/plugin.sh" "$c/made/plugin" | head -5; fi
  out=$(MADE=$c/made python3 "$c/checked/test.py" "${4:-Spelled}" 2>&1); n=$(echo "$out" | grep -c "${5:-^DIFFERENT\|^REFUSED}"); echo "$1: $n lines differ; $(echo "$out" | tail -1 | cut -c1-60)"
  if [ "$2" ]; then [ "$n" != 0 ]; else [ "$n" = 0 ] && echo "$out" | grep -q ' tests, [1-9][0-9]* the same,'; fi || { echo "NOT AS IT SHOULD BE: $1"; bad=1; [ "$2" ] || echo "$out" | tail -5 | cut -c1-500; }
}
plant "no fault" ""
plant "patError by its spelling" 's/^throws v = /throws v = occNameString (occName v) `elem` ["patError", "recSelError"] || /'
plant "an equality counted as a strict field" 's/, not (isCoVarType (scaledThing t))\]/, const True (isCoVarType (scaledThing t))]/'
plant "names made up by GHC numbered with the others" 's/alike (sayable ++ made)/alike (map fst tops)/'
plant "two things with the same spelling, of which the first keeps the name" 's/number alike (/number [] (/' PrintCore.hs Alike '^DIFFERENT'
# see `afterSimpleOptimiser` in PrintCore.hs
case $("$GHC_TREE/_build/stage1/bin/ghc" --numeric-version) in
  9.*) echo "printed before the simple optimiser: not planted, since this GHC runs it before any plugin";;
  *) plant "printed before the simple optimiser" 's/before ++ pass : new : rest/before ++ new : pass : rest/' PrintCore.hs Optimised;;
esac
plant "no fault in the cuts" "" cuts.core Cuts
plant "naturalMul evaluates both" 's/^\(`[^ ]*:naturalMul = \).* -- /\1(lam (lam (op times (var 1) (var 0)))) -- /' cuts.core Cuts
plant "integerToWord evaluates nothing" 's/^\(`[^ ]*:integerToWord = \).* -- /\1(lam (app (con 0) (op add (lit 0) (op add (lit_int (pos 0)) (var 0))))) -- /' cuts.core Cuts
plant "integerAdd evaluates the second first" 's/^\(`[^ ]*:integerAdd = \).* -- /\1(lam (lam (op add (var 0) (var 1)))) -- /' cuts.core Cuts
plant "integerQuotRem makes a pair of unevaluated numbers" 's/^\(`[^ ]*:integerQuotRem = \).* -- /\1(lam (lam (app (app (con 0) (op quot (var 1) (var 0))) (op rem (var 1) (var 0))))) -- /' cuts.core Cuts
plant "a name of another package without the package" 's/ ++ elsewhere m ++ / ++ /' PrintCore.hs Packages '^DIFFERENT'
plant "an exception as a constructor without fields" 's/:errorCallException = (lam raise)/:errorCallException = (lam (con 0))/' cuts.core Weaker '^DIFFERENT t_taken [a-z]* \['
# WHAT, a sed script for Primitives.hs: rebuilds the operations and their test
operation() {
  rm -rf "$c"; mkdir -p "$c/made"; cp -r "$kit/trusted" "$kit/checked" "$c/"; for x in library plugin; do ln -sfn "$made/$x" "$c/made/$x"; done
  sed -i "$2" "$c/trusted/Primitives.hs"; ! cmp -s "$c/trusted/Primitives.hs" "$kit/trusted/Primitives.hs" || { echo "$1: not planted"; bad=1; return; }
  MADE=$c/made "$c/checked/tool.sh" "$c/made/tools" 2> "$c/made/tool.err" && "$c/made/tools/tool" primitives "$GHC_TREE" "$c" "$c/made/primitives.core" && mkdir -p "$c/made/tests" && "$c/made/tools/tool" test "$GHC_TREE" "$c" "$c/made/tests/Prims.hs" || { echo "$1: not made"; bad=1; return; }
  n=$(MADE=$c/made python3 "$c/checked/test.py" Prims 2>&1 | grep '^DIFFERENT' | cut -d' ' -f2 | sort -u | wc -l); echo "$1: $n tests differ"; [ "$n" != 0 ] || { echo "NOT AS IT SHOULD BE: $1"; bad=1; }
}
operation "a shift by one place too many" 's/two = op "power" (lit 2) (op "add" (lit 0) (y 1))/two = op "power" (lit 2) (op "add" (op "add" (lit 0) (y 1)) (lit 1))/'
operation "or for xor" 's/fun 2 (ofDigits w (op o (digits/fun 2 (ofDigits w (op (if o == "bxor" then "bor" else o) (digits/'
operation "a shift to the left without the cut to the width" 's/near w (within w (op "times"/near w (id (op "times"/'
operation "a signed shift that rounds to 0" 's/op "fdiv" (toWhole (x 1))/op "quot" (toWhole (x 1))/'
rm -rf "$made/fault"; exit $bad
