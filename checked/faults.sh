#!/bin/sh
# usage: checked/faults.sh [printer | trees]
#
# Runs one of its two parts, or both without an argument.
#
# `printer` plants each repaired fault of the printer again, and also wrong
# strictness in cuts and wrong operations, in a copy of the kit under MADE,
# which it removes at the end, and runs a module of tests. Each fault has to
# make a test fail. The library is the one that was printed without a fault.
#
# `trees` changes a tree that is already put together, or a file of the kit
# after that. prove.sh has to detect each change, for the reason that is written
# beside it.
kit=$(cd "$(dirname "$0")/.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); c=$made/fault${1:+.$1}; bad=0 wrong=  # a folder for each part, since both may run at once
no() { echo "NOT AS IT SHOULD BE: $1"; bad=1; wrong="$wrong; $1"; }
export GHC_TREE=$(realpath "${GHC_TREE:-$kit/../ghc}") RATTLE_TREE=$(realpath "${RATTLE_TREE:-$kit/../rattle}") ANTT=$(realpath "${ANTT:-$kit/antt-target/release/antt}")
# WHAT, a sed script, the file that it changes (default: PrintCore.hs), the test
# (default: Spelled), the lines that show the fault. If the test fails without a
# fault, its last lines are printed.
plant() {
  f=trusted/${3:-PrintCore.hs}; mkdir -p "$c/made"; cp -r "$kit/trusted" "$kit/checked" "$c/"; for x in library primitives.core tools; do ln -sfn "$made/$x" "$c/made/$x"; done
  sed -i "$2" "$c/$f"; [ "$2" = "" ] || ! cmp -s "$c/$f" "$kit/$f" || { no "$1: not planted"; return; }
  if [ "${3:-PrintCore.hs}" != PrintCore.hs ]; then rm -rf "$c/made/plugin"; ln -sfn "$made/plugin" "$c/made/plugin"; else rm -rf "$c/made/plugin"; MADE=$c/made "$c/checked/plugin.sh" "$c/made/plugin" | head -5; fi
  out=$(MADE=$c/made python3 "$c/checked/test.py" "${4:-Spelled}" 2>&1); n=$(echo "$out" | grep -c "${5:-^DIFFERENT\|^REFUSED}"); echo "$1: $n lines differ; $(echo "$out" | tail -1 | cut -c1-60)"
  if [ "$2" ]; then [ "$n" != 0 ]; else [ "$n" = 0 ] && echo "$out" | grep -q ' tests, [1-9][0-9]* the same,'; fi || { no "$1"; [ "$2" ] || echo "$out" | tail -5 | cut -c1-500; }
}
if [ "$1" != trees ]; then
plant "no fault" ""
plant "patError by its spelling" 's/^throws v = /throws v = occNameString (occName v) `elem` ["patError", "recSelError"] || /'
plant "an equality counted as a strict field" 's/, not (isCoVarType (scaledThing t))\]/, const True (isCoVarType (scaledThing t))]/'
plant "names made up by GHC numbered with the others" 's/alike (sayable ++ made)/alike (map fst tops)/'
plant "two things with the same spelling, of which the first keeps the name" 's/number alike (/number [] (/' PrintCore.hs Alike '^DIFFERENT'
plant "a variable of the printer that GHC uses too" 's/^unused = .*/unused = mkWildValBinder ManyTy unitTy/' PrintCore.hs Wild '^DIFFERENT'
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
  sed -i "$2" "$c/trusted/Primitives.hs"; ! cmp -s "$c/trusted/Primitives.hs" "$kit/trusted/Primitives.hs" || { no "$1: not planted"; return; }
  MADE=$c/made "$c/checked/tool.sh" "$c/made/tools" 2> "$c/made/tool.err" && "$c/made/tools/tool" primitives "$GHC_TREE" "$c" "$c/made/primitives.core" && mkdir -p "$c/made/tests" && "$c/made/tools/tool" test "$GHC_TREE" "$c" "$c/made/tests/Prims.hs" || { no "$1: not made"; return; }
  n=$(MADE=$c/made python3 "$c/checked/test.py" Prims 2>&1 | grep '^DIFFERENT' | cut -d' ' -f2 | sort -u | wc -l); echo "$1: $n tests differ"; [ "$n" != 0 ] || { no "$1"; }
}
operation "a shift by one place too many" 's/two = op "power" (lit 2) (op "add" (lit 0) (y 1))/two = op "power" (lit 2) (op "add" (op "add" (lit 0) (y 1)) (lit 1))/'
operation "or for xor" 's/fun 2 (ofDigits w (op o (digits/fun 2 (ofDigits w (op (if o == "bxor" then "bor" else o) (digits/'
operation "a shift to the left without the cut to the width" 's/near w (within w (op "times"/near w (id (op "times"/'
operation "a signed shift that rounds to 0" 's/op "fdiv" (toWhole (x 1))/op "quot" (toWhole (x 1))/'
fi
# leaves an old cache in the place where prove.sh fills a new one: it is from a
# version of the tree with one more module, which has a hole
older() {
  mkdir "$src/../second"; cp "$src/src/Lib.antt" "$c/Lib"; echo 'pub mod Older' >> "$src/src/Lib.antt"; printf 'from Prim.Native.Nat use ℕ\n\npub older : ℕ\nolder = ?left\n' > "$src/src/Older.antt"
  (cd "$src" && ANTT_CACHE_DIR=$(realpath ../second) "$kit/checked/on" "$ANTT" check --allow-holes -j 1 src > /dev/null 2>&1); cp "$c/Lib" "$src/src/Lib.antt"; rm "$src/src/Older.antt"
  [ -f "$src/../second/Deep.Older.oantt" ] || { no "older: not planted"; }
}
# what is done to the tree first, and the second kernel for prove.sh, by default
# the usual one
before=: second=$ANTT_CORE
# WHAT, TREE, a file of its src/ or, if the name has a /, of the kit, a sed
# script for it, STATUS:PATTERN with the exit status of prove.sh and a pattern
# in its output, and the line of proofs.list for the tree if it is not the usual
# one
tree() {
  rm -rf "$c"; mkdir -p "$c/made/trees"; cp -r "$kit/trusted" "$kit/checked" "$c/"; cp -r "$made/trees/$2" "$c/made/trees/"; for x in library plugin primitives.core tools zlib; do ln -sfn "$made/$x" "$c/made/$x"; done
  # the project file has the path of the copy
  MADE=$c/made "$c/checked/project.sh" "$c/made/trees/$2"
  src=$c/made/trees/$2/antt; case $3 in */*) f=$c/$3;; *) f=$src/src/$3;; esac; cp "$f" "$c/before"; sed -i "$4" "$f"; [ "$4" = "" ] || ! cmp -s "$f" "$c/before" || { no "$1: not planted"; return; }
  $before
  # AnTT refuses an axiom that the project file does not allow
  sed -n 's/^ *axiom \([^ ]*\) .*/\1/p' "$f" | while read -r x; do sed -i "s/}\$/, \"axioms\": [\"Deep.${3%.antt}.$x\"]}/" "$src/antt-project.json"; done
  [ ! "$6" ] || { sed -i "s/^$2 .*/$6/" "$c/checked/proofs.list"; MADE=$c/made "$c/checked/prove.sh" accept "$2" > /dev/null 2>&1; }
  out=$(MADE=$c/made ANTT_CORE=$second "$c/checked/prove.sh" "$2" 2>&1); code=$?; said=$(echo "$out" | grep -e "${5#*:}" | head -1 | cut -c1-200); echo "$1: exit $code; $said"
  [ $code = "${5%%:*}" ] && [ "$said" ] || { echo "$out" | tail -5 | cut -c1-300 >&2; no "$1"; }
}
if [ "$1" != printer ]; then
tree "no fault in a tree" walk EqSevens.antt "" '0:^walk: exit 0; .*; both kernels$'
tree "a theorem taken out of its file" walk EqSevens.antt '/^-- the Core of z`sevens on the trusted/,$d' '1:SaidSevens.antt: rejected'
tree "a premise that cannot be met" walk EqSevens.antt '/^-- the same at given arguments/,$d; s/^pub sevens-right : /&◌≡◌ {A = ℕ} 0 1 → /; s/^sevens-right =/sevens-right _ =/' '1:SaidSevens.antt: rejected'
tree "another type and another function under the names of the theorem" walk EqSevens.antt '/^-- the same at given arguments/,$d; s/^pub sevens-right : .*/pub sevens-right : Computes z`walk walk_type (if_ walk_type walk_ok walk_F)/; /^sevens-right =/,/^$/c sevens-right = walk-right' '1:SaidSevens.antt: rejected'
tree "a changed machine" walk Machine.antt 's/^  calculate add m n = .*/  calculate add m n = ready (number (n + m))/' '1:Machine.antt differs from'
tree "a changed program" walk Program.antt 's/^program z`sevens = \(.*\)/program z`sevens = lam (app (\1) (var 0))/' '1:Program.antt differs from'
tree "a Haskell file that is newer than the tree" walk checked/programs/Walk.hs 's/x + 7/x + 8/' '1:not made from programs/Walk.hs'
tree "a handwritten file that is newer than the tree" walk checked/proofs/walk/walk.antt 's/^walk next from = .*/walk next from = []/' '1:not made from the current handwritten files'
# a theorem that holds only where 0 is 1, and one whose premise is a claim about
# a function that is wrong for some arguments: both are true, and say nothing
tree "a condition that no argument meets" walk EqSevens.antt 's/^\(sevens_ok .*\) = true$/\1 = eqb 0 1/' '1:CaseSevens.antt: rejected.* NO CASE'
tree "a claim that is not true as a premise" walk EqSevens.antt '$a \
\
pub claimed : Computes z`walk walk_type walk_F → Computes z`sevens sevens_type (if_ sevens_type sevens_ok sevens_F)\
claimed _ = sevens-right' '1:EqSevens.claimed: NO CASE: it has no case' 'walk Walk sevens walk # EqSevens.claimed'
tree "an axiom that one lemma rests on" walk EqSevens.antt '$a \
\
axiom given : ◌≡◌ {A = ℕ} 0 1\
\
pub rests : ◌≡◌ {A = ℕ} 0 1\
rests = given' '1:EqSevens.given is an axiom\|EqSevens.given is assumed'
tree "a theorem that cases.list gives no case" walk checked/cases.list '$a walk sevens NO CASE: planted' '0:^0 proved; NO CASE .*: walk$'
tree "a theorem on an order, for which cases.list has none that obeys the laws" orderprops checked/cases.list '/^orderprops p_largestThere /d' '1:CasePLargestThere.antt: rejected.* NO CASE'
tree "a tree that is conditional" symbols EqSymbols.antt "" '0:^0 proved; conditional, not proved: symbols$'
before=older
tree "a cache of an older text in the way" walk EqSevens.antt "" '0:^walk: exit 0; .*; both kernels$'
before=:; second=$made/tmp/refuses; mkdir -p "$made/tmp"; printf '#!/bin/sh\nexit 1\n' > "$second"; chmod +x "$second"
tree "a second kernel that refuses" walk EqSevens.antt "" '1:SECOND KERNEL: antt-core ends with 1'
second=/nowhere/antt-core
tree "no second kernel" walk EqSevens.antt "" '1:SECOND KERNEL: there is no antt-core'
second=$ANTT_CORE
tree "no fault in a tree with a theorem by hand" sums SumsFinal.antt "" '0:^1 proved$'
tree "an axiom in a module by hand" sums SumsFinal.antt '$a \
\
axiom given : ◌≡◌ {A = ℕ} 0 1' '1:SumsFinal.given is an axiom\|SumsFinal.given is assumed'
tree "a theorem by hand that says less" sums SumsFinal.antt 's/^    → OnlyTransfers calls × ReadAll calls × Says .*/    → OnlyTransfers calls/; s/^sums-final = final prototype-right/sums-final calls status ends none = (final prototype-right calls status ends none).0/' '1:does not say the same as in statements.record'
tree "a case by hand with a premise left" sums SumsCase.antt 's/^from std.Path use refl$/from std.Path use refl, ◌≡◌/; s/^pub sums-case : /&◌≡◌ {A = ℕ} 0 1 → /; s/^sums-case = /sums-case _ = /' '1:SumsCase.sums-case has premises left'
fi
rm -rf "$c"; [ $bad = 0 ] || echo "all that is not as it should be:${wrong#;}"; exit $bad
