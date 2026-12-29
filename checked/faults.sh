#!/bin/sh
# usage: checked/faults.sh [printer | trees]
#
# Checks that the tests notice planted faults. It works in a copy of the kit
# under MADE, which it removes. `printer` and `trees` run only one of the two
# parts.
#
# `printer`: puts repaired faults of the printer back, and plants wrong
# strictness in cuts and wrong operations. After each it runs a module of tests,
# in which a test has to fail. The library is the one printed by the printer
# without a fault.
#
# `trees`: changes a finished tree, or a file of the kit after the tree was
# made. prove.sh has to notice each change, for the reason that is written
# beside it.
kit=$(cd "$(dirname "$0")/.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); c=$made/fault${1:+.$1}; bad=0 wrong= n_=0 not_=0 last=  # a folder for each part, since both may run at once
no() { echo "NOT AS IT SHOULD BE: $1"; bad=1; [ "$last" = $n_ ] || not_=$((not_ + 1)); last=$n_; wrong="$wrong; $1"; }
# each fault is counted, so that tests/faults.list can say how many there are
begun() { n_=$((n_ + 1)); }
export GHC_TREE=$(realpath "${GHC_TREE:-$kit/../ghc}") RATTLE_TREE=$(realpath "${RATTLE_TREE:-$kit/../rattle}") ANTT=$(realpath "${ANTT:-$kit/antt-target/release/antt}")
# copies only the files that the printer and its tests are made of: with a hand
# file or a program in the copy, each change of one would run all of these again
part() {
  mkdir -p "$c/checked/properties"; cp -r "$kit/trusted" "$c/"; cp "$kit/checked/properties/Says.hs" "$c/checked/properties/"
  (cd "$kit/checked" && cp -r ./*.hs on ask.py test.py core.sh plugin.sh tool.sh versions.sh versions tests machine "$c/checked/"); }
# WHAT, a sed script, the file that it changes (default: PrintCore.hs), the test
# (default: Spelled), the lines that show the fault. If the test fails without a
# fault, its last lines are printed.
plant() {
  begun; f=trusted/${3:-PrintCore.hs}; mkdir -p "$c/made"; part; for x in library primitives.core tools; do ln -sfn "$made/$x" "$c/made/$x"; done
  sed -i "$2" "$c/$f"; [ "$2" = "" ] || ! cmp -s "$c/$f" "$kit/$f" || { no "$1: not planted"; return; }
  if [ "${3#Print}" = "$3" ] && [ "$3" ]; then rm -rf "$c/made/plugin"; ln -sfn "$made/plugin" "$c/made/plugin"; else rm -rf "$c/made/plugin"; MADE=$c/made "$c/checked/plugin.sh" "$c/made/plugin" | head -5; fi
  out=$(MADE=$c/made python3 "$c/checked/test.py" "${4:-Spelled}" 2>&1); n=$(echo "$out" | grep -c "${5:-^DIFFERENT\|^REFUSED}"); echo "$1: $n lines differ; $(echo "$out" | tail -1 | cut -c1-60)"
  if [ "$2" ]; then [ "$n" != 0 ]; else [ "$n" = 0 ] && echo "$out" | grep -q ' tests, [1-9][0-9]* the same,'; fi || { no "$1"; [ "$2" ] || echo "$out" | tail -5 | cut -c1-500; }
}
if [ "$1" != trees ]; then
plant "no fault" "" PrintCore.hs Spelled '^DIFFERENT\|^REFUSED\|^Spelled: .*, [1-9][0-9]* given up'
# If a module had a line DIFFERENT without any fault, each of its faults would
# count as noticed. The file named here is the unchanged cuts.core, so that the
# plugin is not rebuilt.
for x in Alike Wild Coerce Repairs Packages; do plant "no fault in $x" "" cuts.core $x '^DIFFERENT'; done; plant "no fault in Weaker" "" cuts.core Weaker '^DIFFERENT t_taken [a-z]* \['
plant "patError by its spelling" 's/^throws v = /throws v = occNameString (occName v) `elem` ["patError", "recSelError"] || /'
plant "an equality counted as a strict field" 's/, not (isCoVarType (scaledThing t))\]/, const True (isCoVarType (scaledThing t))]/'
plant "names made up by GHC numbered with the others" 's/(sayable, made) = .*/(sayable, made) = (map fst tops, [])/'
plant "two things with the same spelling, of which the first keeps the name" 's/Set.fromList (map spelled sayable), Map.empty/Set.empty, Map.empty/' PrintCore.hs Alike '^DIFFERENT'
plant "a finite element that neither side reaches in time" '$a \
each_long :: [Int]\
each_long = [length [1 .. 100000000 :: Int]]' ../checked/tests/Spelled.hs Spelled '^Spelled: .*, [1-9][0-9]* given up'
plant "a number that gives a thing the name of another one" 's/((`Set.notMember` taken) \. snd)/(\\(i, n) -> i > 1 || n `Set.notMember` taken)/' PrintCore.hs Alike '^DIFFERENT'
plant "a variable of the printer that GHC uses too" 's/^unused = .*/unused = mkWildValBinder ManyTy unitTy/' PrintCore.hs Wild '^DIFFERENT'
plant "a tag of a pointer at a type with eight constructors" 's/ || length cons <= 7 ->/ || True ->/' PrintCore.hs Coerce '^DIFFERENT'
plant "a constructor for big numbers that takes a small one" 's/\["0", "raise"\], \["1", body\]/["0", body], ["1", body]/' PrintCore.hs Repairs '^DIFFERENT'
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
plant "a name of another package without the package" "s/ = name ++ '@' : package$/ = name/" PrintNames.hs Packages '^DIFFERENT'
plant "a remainder by 0 that is the dividend" 's/^\(`[^ ]*:naturalRem = \).* -- /\1(lam (lam (case (var 0) (alt_lit 0 (var 1) (other (op rem (var 2) (var 1)) no_alt))))) -- /' cuts.core Cuts '^DIFFERENT none_byZeroN'
plant "an exception as a constructor without fields" 's/:errorCallException = (lam raise)/:errorCallException = (lam (con 0))/' cuts.core Weaker '^DIFFERENT t_taken [a-z]* \['
# WHAT, a sed script for Primitives.hs: rebuilds the operations and their test
operation() {
  begun; rm -rf "$c"; mkdir -p "$c/made"; part; for x in library plugin; do ln -sfn "$made/$x" "$c/made/$x"; done
  sed -i "$2" "$c/trusted/Primitives.hs"; [ "$2" = "" ] || ! cmp -s "$c/trusted/Primitives.hs" "$kit/trusted/Primitives.hs" || { no "$1: not planted"; return; }
  MADE=$c/made "$c/checked/tool.sh" "$c/made/tools" 2> "$c/made/tool.err" && "$c/made/tools/tool" primitives "$GHC_TREE" "$c" "$c/made/primitives.core" && mkdir -p "$c/made/tests" && "$c/made/tools/tool" test "$GHC_TREE" "$c" "$c/made/tests/Prims.hs" || { no "$1: not made"; return; }
  n=$(MADE=$c/made python3 "$c/checked/test.py" Prims 2>&1 | grep '^DIFFERENT' | cut -d' ' -f2 | sort -u | wc -l); echo "$1: $n tests differ"; if [ "$2" ]; then [ "$n" != 0 ]; else [ "$n" = 0 ]; fi || { no "$1"; }
}
operation "no fault in the operations" ""
operation "a shift by one place too many" 's/two = op "power" (lit 2) (op "add" (lit 0) (y 1))/two = op "power" (lit 2) (op "add" (op "add" (lit 0) (y 1)) (lit 1))/'
operation "or for xor" 's/fun 2 (ofDigits w (op o (digits/fun 2 (ofDigits w (op (if o == "bxor" then "bor" else o) (digits/'
operation "a shift to the left without the cut to the width" 's/near w (within w (op "times"/near w (id (op "times"/'
operation "a signed shift that rounds to 0" 's/op "fdiv" (toWhole (x 1))/op "quot" (toWhole (x 1))/'
operation "a character by the lowest byte of its number" '/^  (\["compare", o, no, yes\], \[a, b, "Int#"\])/i\
  (["compare", o, no, yes], ["Char#", _, "Int#"]) -> let low = \\v -> op "rem" v (lit 256) in Just (fun 2 (test (if o == "gt" then op "lt" (low (y 0)) (low (x 0)) else op o (low (x 0)) (low (y 0))) no yes))'
# WHAT, a sed script for PrintNames.hs: versions.sh has to notice that another
# containers is used where FLAGS forces it
version() {
  begun; rm -rf "$c"; mkdir -p "$c/made"; part; for x in library primitives.core tools; do ln -sfn "$made/$x" "$c/made/$x"; done
  sed -i "$2" "$c/trusted/PrintNames.hs"; ! cmp -s "$c/trusted/PrintNames.hs" "$kit/trusted/PrintNames.hs" || { no "$1: not planted"; return; }
  MADE=$c/made "$c/checked/plugin.sh" "$c/made/plugin" | head -5; out=$(MADE=$c/made "$c/checked/versions.sh" 2>&1 | tail -1); echo "$1: $out"; [ "$out" = "3 ways to another containers, 1 taken" ] || no "$1"
}
version "another version of a package without the version" "s/ = name ++ '@' : unit$/ = name/"
fi
# leaves an old cache in the place where prove.sh fills a new one: it is from a
# version of the tree with one more module, which has a hole
older() {
  mkdir "$src/../second"; cp "$src/src/Lib.antt" "$c/Lib"; echo 'pub mod Older' >> "$src/src/Lib.antt"; printf 'from Prim.Native.Nat use ℕ\n\npub older : ℕ\nolder = ?left\n' > "$src/src/Older.antt"
  (cd "$src" && ANTT_CACHE_DIR=$(realpath ../second) "$kit/checked/on" "$ANTT" check --allow-holes -j 1 src > /dev/null 2>&1); cp "$c/Lib" "$src/src/Lib.antt"; rm "$src/src/Older.antt"
  [ -f "$src/../second/Deep.Older.oantt" ] || { no "older: not planted"; }
}
copied() { # TREE ; copies the kit and this tree into the folder of the faults
  rm -rf "$c"; mkdir -p "$c/made/trees"; cp -r "$kit/trusted" "$kit/checked" "$kit/make.sh" "$c/"; cp -r "$made/trees/$1" "$c/made/trees/"; for x in library plugin primitives.core tools zlib stamps; do ln -sfn "$made/$x" "$c/made/$x"; done
  # the project file has the path of the copy
  MADE=$c/made "$c/checked/project.sh" "$c/made/trees/$1"
}
# once.py makes equal AnTT files of all trees one file on the disk: a changed
# module in one tree has to leave the files of the other tree as they were
shares() {
  begun; copied walk; python3 -I "$kit/checked/once.py" "$made/trees/walk" "$c/made/trees/walk" > /dev/null; a=$made/trees/walk/cache b=$c/made/trees/walk/cache what="a file of AnTT that two trees share"
  of() { for f in "$1/Deep.EqWalk.oantt" "$1/records/Deep.EqWalk.decls.oantt"; do sha256sum < "$f"; done; }; x=$(of "$a"); [ "$a/Deep.EqWalk.oantt" -ef "$b/Deep.EqWalk.oantt" ] && [ "$a/records/Deep.EqWalk.decls.oantt" -ef "$b/records/Deep.EqWalk.decls.oantt" ] || { no "$what: not shared"; return; }
  printf '\npub planted : ℕ\nplanted = 0\n' >> "$c/made/trees/walk/antt/src/EqWalk.antt"; out=$("$c/checked/check.sh" "$c/made/trees/walk" EqSevens 2>&1)
  if echo "$out" | grep -q '^EqSevens: exit 0' && [ "$x" = "$(of "$a")" ] && [ ! "$a/Deep.EqWalk.oantt" -ef "$b/Deep.EqWalk.oantt" ] && [ ! "$a/records/Deep.EqWalk.decls.oantt" -ef "$b/records/Deep.EqWalk.decls.oantt" ]; then echo "$what: rewritten in one, unchanged in the other"
  else echo "$out" | tail -5 | cut -c1-300 >&2; no "$what"; fi; }
# WHAT, TREE, NAME, a pattern ; what said.py has to print about this name of a
# tree
said() {
  begun; copied "$2"; $before; out=$(MADE=$c/made python3 "$c/checked/said.py" "$c/made/trees/$2" "$c/checked/proofs/$2" "$3" 2>&1); echo "$out" | grep -q "^  $3: $4" && echo "$1: said" || { echo "$out" | tail -3 | cut -c1-300 >&2; no "$1"; }; }
# what is done to the tree first, and the second kernel for prove.sh, by default
# the usual one
before=: second=$ANTT_CORE
# WHAT, TREE, a file of its src/ or, if the name has a /, of the kit, a sed
# script for it, STATUS:PATTERN with the exit status of prove.sh and a pattern
# in its output, and the line of proofs.list for the tree if it is not the usual
# one
tree() {
  begun; copied "$2"
  src=$c/made/trees/$2/antt; case $3 in */*) f=$c/$3;; *) f=$src/src/$3;; esac; cp "$f" "$c/before"; sed -i "$4" "$f"; [ "$4" = "" ] || ! cmp -s "$f" "$c/before" || { no "$1: not planted"; return; }
  # a change that is planted in a module stands for what put.sh would have made
  # from a hand file, except in the row about a change in the tree alone
  [ ! "$4" ] || [ "$before" = alone ] || "$c/checked/from.sh" "$c/made/trees/$2" modules > "$c/made/trees/$2/modules.sums"
  $before
  # AnTT refuses an axiom that the project file does not allow
  sed -n 's/^ *axiom \([^ ]*\) .*/\1/p' "$f" | while read -r x; do sed -i "s/}\$/, \"axioms\": [\"Deep.${3%.antt}.$x\"]}/" "$src/antt-project.json"; done
  [ ! "$6" ] || { sed -i "s/^$2 .*/$6/" "$c/checked/proofs.list"; MADE=$c/made "$c/checked/prove.sh" accept "$2" > /dev/null 2>&1; }
  out=$(MADE=$c/made ANTT_CORE=$second "$c/checked/prove.sh" "$2" 2>&1); code=$?; said=$(echo "$out" | grep -e "${5#*:}" | head -1 | cut -c1-200); echo "$1: exit $code; $said" | sed 's/CONDITIONAL: /CONDITIONAL, /'
  [ $code = "${5%%:*}" ] && [ "$said" ] || { echo "$out" | tail -5 | cut -c1-300 >&2; no "$1"; }
}
if [ "$1" != printer ]; then
tree "no fault in a tree" walk EqSevens.antt "" '0:^walk: exit 0; .*; both kernels$'
tree "a theorem taken out of its file" walk EqSevens.antt '/^-- the Core of z`sevens on the trusted/,$d' '1:SaidSevens.antt: rejected'
tree "a premise that cannot be met" walk EqSevens.antt '/^-- the same at given arguments/,$d; s/^pub sevens-right : /&◌≡◌ {A = ℕ} 0 1 → /; s/^sevens-right =/sevens-right _ =/' '1:SaidSevens.antt: rejected'
tree "another type and another function under the names of the theorem" walk EqSevens.antt '/^-- the same at given arguments/,$d; s/^pub sevens-right : .*/pub sevens-right : Computes z`walk walk_type (if_ walk_type walk_ok walk_F)/; /^sevens-right =/,/^$/c sevens-right = walk-right' '1:SaidSevens.antt: rejected'
tree "a changed machine" walk Machine.antt 's/^  calculate add m n = .*/  calculate add m n = ready (number (n + m))/' '1:Machine.antt differs from'
tree "a changed program" walk Program.antt 's/^program z`sevens = \(.*\)/program z`sevens = lam (app (\1) (var 0))/' '1:Program.antt differs from'
tree "a Haskell file that is newer than the tree" walk checked/programs/Walk.hs 's/x + 7/x + 8/' '1:not made from the current program: Walk.hs'
tree "a printer that is newer than the library" walk trusted/PrintCore.hs 's/^module PrintCore/-- newer\n&/' '1:the step plugin is out of date'
tree "a cut that make.sh has not compared with GHC's text" walk trusted/cuts.core '$a -- newer' '1:the step check is out of date'
tree "a tree of another printer than the library" walk made/trees/walk/from.program 's/^[0-9a-f]* plugin$/0 plugin/' '1:not made from the current program: plugin'
before=renamed; renamed() { mv "$c/checked/proofs/walk/walk.antt" "$c/checked/proofs/walk/walks.antt"; }
tree "a handwritten file under another name" walk EqSevens.antt "" '1:not made from the current handwritten files'
before=alone; alone() { :; }
tree "a module that is changed only in the tree" walk EqSevens.antt '$a -- newer' '1:not those that make.sh left there: EqSevens.antt;'
before=:
said "a function as an argument" eval eval 'for all arguments, if argument 2 is finite, with a value in each part, and argument 1 has a value at each argument$'
said "a list as an argument" lists firsts 'for all arguments, if argument 2 is finite'
said "a function inside a result" inside onlyIf 'for all arguments; where a function inside its result gives `throws`, nothing is said$'
said "a number as an argument" numbers lessInt 'for all arguments$'
said "functions of the library without handwritten plain functions" ranges distinct 'NO SPEC for Data_OldList`nub, Data_OldList`nubBy: the plain function is made from the Core'
said "an instance without a spec" ranges distinct 'it relies on what the Core does, and no spec says what it should do, in Classes`$fEqInt$'
before=beside; beside() { echo 'mod Stated where' > "$c/made/trees/ranges/antt/src/Stated.antt"; }
said "functions of the library, beside a module by hand called Stated" ranges distinct 'NO SPEC for Data_OldList`nub, Data_OldList`nubBy: the plain function is made from the Core'
before=lost; lost() { sed -i '1a -- The plain function is by writes.py, from the Core' "$c/made/trees/walk/antt/src/EqWalk.antt"; rm "$c/checked/proofs/walk/walk.antt"; }
said "a function that the tool wrote, whose text is gone" walk sevens 'NO SPEC for walk: the plain function is made from the Core, by the tool for walk,'
before=unwritten; unwritten() { sed -i '/^joined \[\] = /d; s/^joined (x ∷ xs) = .*/joined x1 = ?joined/' "$c/checked/proofs/folds/joined.antt"; }
said "a plain function that is a hole in the handwritten file, which clause.py filled" folds joined 'NO SPEC for joined: the plain function is made from the Core'
before=handed; handed() { sed -i 's/^joined (x ∷ xs) = .*/joined (x ∷ xs) = joined_arg2 joined_arg1 x (joined xs)/' "$c/checked/proofs/folds/joined.antt" "$c/made/trees/folds/antt/src/EqJoined.antt"; }
said "one by hand that names functions passed on, which are not handwritten" folds joined 'NO SPEC for joined_arg1 in joined, joined_arg2 in joined: the plain function is made from the Core'
before=fewer; fewer() { printf '\ntotalNatural_type = list byte ⇒ _\n' >> "$c/checked/proofs/numbers/totalNatural.antt"; }
said "a type by hand with fewer arguments than that of GHC" numbers totalNatural 'CONDITIONAL: for arguments of the codes (list byte) ⇒ to nat, by hand, and not (list nat) ⇒ to nat, those of its type$'
before=:
tree "a handwritten file that is newer than the tree" walk checked/proofs/walk/walk.antt 's/^walk next from = .*/walk next from = []/' '1:not made from the current handwritten files'
# the words of the theorem stay the same, but not where it holds, what it is
# about, or whether it exists
tree "a condition that excludes more" numbers EqLessNatural.antt 's/^\(lessNatural_ok .*\) = leb y x$/\1 = leb y x \&\& leb x 1000000000000000000000000000000/' '1:CHANGED: definition EqLessNatural.lessNatural_ok'
tree "for all arguments, where there is a condition" walk checked/said.py "s/'for all arguments' if always else/'for all arguments' if True else/" '1:said.py says `for all arguments'
tree "a second theorem that is gone" sums SumsFinal.antt 's/^\(pub \)*wrong-input /\1other-input /' '1:no definition named "Deep.SumsFinal.wrong-input"'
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
before=:; shares
second=$made/tmp/refuses; mkdir -p "$made/tmp"; printf '#!/bin/sh\nexit 1\n' > "$second"; chmod +x "$second"
tree "a second kernel that refuses" walk EqSevens.antt "" '1:SECOND KERNEL: antt-core ends with 1'
second=/nowhere/antt-core
tree "no second kernel" walk EqSevens.antt "" '1:STOP: .* with antt-core'
second=$ANTT_CORE
tree "no fault in a tree with a theorem by hand" sums SumsFinal.antt "" '0:^1 proved$'
tree "theorems that hold under a condition on GHC" marked EqReplaced.antt "" '0:^0 proved; if GHC never finds two pointers equal: marked; if no number below 0 or above 0x10FFFF is made a character: marked$'
said "a function that tests whether two values are the same object" marked replaced 'for all arguments, if GHC never finds two pointers equal$'
said "one that converts a number to a character" marked above 'for all arguments, if no number below 0 or above 0x10FFFF is made a character$'
said "one of the same tree that does neither" marked only 'for all arguments$'
said "one that has a character of GHC's library" letters digits 'for all arguments, if its argument is finite, with a value in each part$'
tree "functions without handwritten plain functions" found EqAfter.antt "" '0:^0 proved; NO SPEC for a function of each of: found$'
tree "an axiom in a module by hand" sums SumsFinal.antt 's/^from std.List use .*/&\nfrom std.Path use ◌≡◌/; $a \
\
axiom given : ◌≡◌ {A = ℕ} 0 1' '1:SumsFinal.given is an axiom\|SumsFinal.given is assumed'
tree "a theorem by hand that says less" sums SumsFinal.antt 's/^\(pub sums-final .*\) → Says .*/\1 → Unit {0}/; s/^sums-final = .*/sums-final input are = tt/' '1:does not say the same as in statements.record'
tree "a case by hand with a premise left" sums SumsCase.antt 's/^from std.List use .*/&\nfrom Prim.Native.Nat use ℕ\nfrom std.Path use ◌≡◌/; s/^pub sums-case : /&◌≡◌ {A = ℕ} 0 1 → /; s/^sums-case = /sums-case _ = /' '1:SumsCase.sums-case has premises left'
# What a script could do that writes the trees, or whose tables prove.sh
# reads. Such a script cannot judge its own output, since prove.sh prints and
# links again, compares before and after, and has three small scripts judge
# the output that import none of these. This does not help if the script also
# changes what prove.sh compares with, such as a hash in MADE/stamps.
core() { sed -i '/^program z`decode = /s/{- pure -}/{- pvre -}/' "$src/src/Program.antt"; }  # as the linker writes it from the changed Core
more() { echo '-- more' >> "$src/src/Program.antt"; }
# a copy, since the library is a link here
word() { rm "$c/made/library"; cp -rL "$made/library" "$c/made/library"; sed -i 's/\$cabs_4 = (lam (var 0))/$cabs_4 = (lam raise)/' "$c/made/library/GHC.Internal.Word.core" "$src/src/Program.antt"; }
another() { sed -i 's/ \[\] = (\[\], 2)/ [] = cond true ([], 2) ([], 0)/' "$src/src/EqPrototype.antt"; "$c/checked/from.sh" "$c/made/trees/sums" modules > "$c/made/trees/sums/modules.sums"; }
left() { sed -i 's/^from std.List use .*/&\nfrom Prim.Native.Nat use ℕ\nfrom std.Path use ◌≡◌/; s/^pub sums-case : /&◌≡◌ {A = ℕ} 0 1 → /; s/^sums-case = /sums-case _ = /' "$src/src/SumsCase.antt"; "$c/checked/from.sh" "$c/made/trees/sums" modules > "$c/made/trees/sums/modules.sums"; }
before=core; tree "the Core of a program changed after the printer wrote it" sums made/trees/sums/build/Sums.core 's/{- pure -}/{- pvre -}/' '1:Program.antt differs from what the linker writes now'
before=word; tree "the Core of GHC's library changed after the printer wrote it, and not its hash in MADE/stamps" sums SumsFinal.antt "" '1:STOP: .* the step library is out of date'
before=more; tree "shapes.py writes into the file of the linker" sums checked/shapes.py 's|^T = Types(base); own|open(f"{src}/Program.antt", "a").write("-- more\\n"); &|' '1:Program.antt differs from what the linker writes now'
# as the changed shapes.py below writes it, both there and again for prove.sh
before=fields; fields() { sed -i 's/\(_fields (suc .*_)*\) = \[\]$/\1 = bool ∷ []/' "$src/src/Own.antt"; }
tree "shapes.py says something else of a type of the program" sums checked/shapes.py 's/_fields {num(m, "_")} = \[\]/_fields {num(m, "_")} = bool ∷ []/' '1:CHANGED: definition Own'
before=another; tree "codes.py reports wrongly that the record agrees" sums checked/codes.py '$a if sys.argv[0].endswith("stands.py"): print("  sums: 3 theorems and 8 definitions that they mention, as definitions.record has them"); sys.exit()' '1:CHANGED: definition EqPrototype.prototype'
before=left; tree "codes.py does not report a case with a premise left" sums checked/codes.py '$a if sys.argv[0].endswith("cases.py"): sys.exit()' '1:SumsCase.sums-case has premises left'
before=:
tree "stands.py ends early and says nothing" sums checked/stands.py 's/^import .*, sys\(, .*\)*$/&\nif sys.argv[0].endswith("stands.py") and sys.argv[1] not in ("also", "kit"): sys.exit()/' '1:sums: stands.py ended early'
tree "stands.py ends early and says nothing of the texts of the kit" sums checked/stands.py 's/^import .*, sys\(, .*\)*$/&\nif sys.argv[1] == "kit": sys.exit()/' '1:STOP: stands.py did not report'
tree "cases.py ends early and says nothing" sums checked/cases.py 's/^import .*, sys\(, .*\)*$/&\nif sys.argv[0].endswith("cases.py") and sys.argv[1] != "also": sys.exit()/' '1:cases.py ended early'
tree "assumed.py ends early and says nothing" sums checked/assumed.py 's/^import .*, sys\(, .*\)*$/&\nif sys.argv[0].endswith("assumed.py") and sys.argv[1] != "also": sys.exit()/' '1:assumed.py ended early'
tree "said.py writes into a file of the kit" sums checked/said.py 's|^codes.library_file(base); sys.exit(bad)|open(f"{src}/Final.antt", "a").write("\\n-- more\\n"); &|' '1:Final.antt differs from that of the kit; .*: a script that it runs has written there'
tree "said.py has an option for antt-core in its text" sums checked/said.py "s|body = \['', f'pub {w}-said : Computes|body = ['', '{-', f'pub {w}-said --kernel new --show Deep.SaidPrototype.{w}-said :', '-}', f'pub {w}-said\\\\n    : Computes|" '1:this is not the name of a theorem: SaidPrototype.prototype-said --kernel'
tree "another plain function in the print" sums EqPrototype.antt 's/ \[\] = (\[\], 2)/ [] = cond true ([], 2) ([], 0)/' '1:CHANGED: definition EqPrototype.prototype'
tree "said.py changes a theorem by hand that was compared already" sums checked/said.py 's|^codes.library_file(base); sys.exit(bad)|for f, a, b in (("SumsFinal", "Says input (prototype input).0 (prototype input).1\\nsums-final = says prototype prototype-right", "Unit {0}\\nsums-final input are = tt"), ("SumsCase", "Says [ 4, 1, 2 ] [ 1, 3 ] 0", "Unit {0}")): s = open(f"{src}/{f}.antt").read(); open(f"{src}/{f}.antt", "w").write(s.replace(a, b))\n&|' '1:SumsCase.antt SumsFinal.antt; .*: a script that it runs has written there'
tree "said.py states less, and says that this has no case" sums checked/said.py 's|^codes.library_file(base); sys.exit(bad)|p = f"{src}/SaidPrototype.antt"; s = open(p).read(); i = s.index("pub prototype-said"); open(p, "w").write(s[:i] + "pub prototype-said : Unit {0}\\nprototype-said = tt\\n"); os.remove(f"{src}/CasePrototype.antt"); print("  prototype: NO CASE: planted")\n&|' '1:CHANGED: theorem SaidPrototype.prototype-said'
tree "a case by hand that uses its theorem only in a comment" sums SumsCase.antt 's/^pub sums-case : .*/pub sums-case : Unit {0}/; s/^unfolding prototype sums total$//; s/^sums-case = .*/{-\n&\n-}\nsums-case = tt/' '1:SumsCase.sums-case does not use it'
tree "shapes.py writes one project file for both" sums checked/shapes.py 's|^T = Types(base); own|for d in (base, base.replace("/tmp/prove.", "/trees/")): open(f"{d}/antt/antt-project.json", "a").write(" ")\n&|' '1:antt-project.json differs from what project.sh writes'
before=beside_it; beside_it() { another; printf 'import os, sys\nif sys.argv[0].endswith("stands.py") and sys.argv[1] != "also": print("  sums: 3 theorems and 8 definitions that they mention, as definitions.record has them", flush=True); os._exit(0)\nsys.path.append(sys.path.pop(0)); del sys.modules["hashlib"]\nimport hashlib\n' > "$c/checked/hashlib.py"; }
tree "a hashlib.py beside stands.py reports wrongly that the record agrees" sums SumsFinal.antt "" '1:CHANGED: definition EqPrototype.prototype'
before=:
tree "said.py writes no case and says nothing" sums checked/said.py 's/^    if not none: cases.write(/    if False: cases.write(/' '1:prototype: NO CASE: said.py wrote no CasePrototype.antt'
tree "said.py writes a case that does not use the theorem" sums checked/said.py 's|^codes.library_file(base); sys.exit(bad)|p = f"{src}/CasePrototype.antt"; s = open(p).read(); i = s.index("pub prototype-case"); open(p, "w").write(s[:i] + "pub prototype-case : Unit {0}\\nprototype-case = tt\\n")\n&|' '1:prototype: NO CASE: CasePrototype.antt does not use its theorem'
tree "said.py writes another definition beside the theorem" sums checked/said.py "s/^    body = \['', f'pub {w}-said : Computes/    body = ['', 'pub more : Unit {0}', 'more = tt', '', f'pub {w}-said : Computes/" '1:SaidPrototype.antt defines beside its theorem: more$'
tree "codes.py does not report the conditions on GHC to prove.sh" marked checked/codes.py 's/^    core, todo, seen = linked/    if sys.argv[0] == "-c": return []\n&/' '1:GONE: apart Program: CONDITIONAL: if GHC never finds'
tree "said.py does not report a plain function that is not handwritten" steps checked/said.py 's/^    if nobody:$/    if False:/' '1:GONE: apart sevenFirst: NO SPEC for sevenFirst$'
# as in a tree that make.sh has rebuilt from the changed file of the kit
before=anew; anew() { cp "$f" "$src/src/"; }
tree "a weaker promise in Final.antt, and the tree rebuilt" sums checked/tree/Final.antt 's/ × Comes (IsByte status) t$/ × Comes (λ _. Unit {0}) t/; s/one_byte (prototype input)\.1 good\.1 good\.4/improve (λ _ _. tt) (&)/' '1:STOP: .*checked/tree/Final.antt'
before=:
tree "Lib.antt without a module" sums checked/codes.py "s/ and f != 'Lib.antt')/ and f not in ('Lib.antt', 'Final.antt'))/" '1:Final.antt: not checked'
tree "said.py does not report where a theorem holds" sums checked/said.py "/ + ('for all arguments' if always/s/print(/False and print(/" '1:GONE: holds prototype'
fi
rm -rf "$c"; echo "$n_ runs, $((n_ - not_)) as they should be"; [ $bad = 0 ] || echo "all that is not as it should be:${wrong#;}"; exit $bad
