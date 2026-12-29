#!/bin/sh
# usage: checked/properties/faults.sh [harness|proofs]
#
# Plants faults in a copy of the harness. For each of them `properties.sh bite`
# has to print the wrong verdict that the fault causes for a claim. Then it
# plants faults in copies of the trees numbersprops, totalprops and treeprops,
# which have to exist and be proved: no property of the copy may be called
# proved then.
#
# `harness` and `proofs` run only one of the two parts. It ends with 1 if a
# fault is not reported.
here=$(cd "$(dirname "$0")" && pwd); kit=$(dirname "$here"); made=$(cd "${MADE:-$kit/../made}" && pwd); bad=0
change() { # FILE TEXT INSTEAD ; TEXT has to occur there exactly once
  python3 -I -c 'import sys
f, a, b = sys.argv[1:]; s = open(f).read(); assert s.count(a) == 1, a
open(f, "w").write(s.replace(a, b))' "$@" || { bad=1; return 1; }; }
# FOLDER HARNESS ; in a separate folder, since the check `bite` may run at the
# same time
bite() { mkdir -p "$1"; PROPERTIES_OUT=$1 HARNESS=$2 MADE=$made "$kit/properties.sh" bite > "$1/said" 2>&1; }
# WORDS SAID ; whether a claim has another verdict than the one in its name, and
# SAID has the WORDS that the harness prints because of this fault: a run that
# dies for another reason has not noticed the fault
heard() {
  tail -1 "$2" | grep -q ' claims, [1-9][0-9]* with another verdict' && grep -q "$1" "$2"; }
# NAME WORDS FILE TEXT INSTEAD ; if GHC refuses the harness, that does not count
# as noticed
plant() {
  d=$made/properties/faults/$1; mkdir -p "$d/harness"; cp "$here"/harness/*.hs "$d/harness/"; change "$d/harness/$3" "$4" "$5" || return
  SLOW=$third bite "$d" "$d/harness"; if heard "$2" "$d/said"; then echo "$1: noticed; $(tail -1 "$d/said")"
  else echo "$1: NOT NOTICED, without the words $2; $(tail -1 "$d/said" | cut -c1-300)"; bad=1; fi
}
# of the time for a claim that has no answer, since the run for each fault would
# wait for that claim
third=$(awk "BEGIN {print ${SLOW:-1} * 0.3}")
if [ "$1" != proofs ]; then
bite "$made/properties/faults/none" "$here/harness" || { echo "the harness without a fault: NOT AS IT SHOULD BE; $(tail -1 "$made/properties/faults/none/said" | cut -c1-300)"; bad=1; }
claims=$made/properties/faults/none/BiteProps
SLOW=0.1 "$kit/on" "$claims" | grep -q '^Bite.p_no_slow: no answer, not within 2 s' || { echo "a tenth of the time, set by SLOW: NOT HEEDED"; bad=1; }
"$kit/on" "$claims" 72 many 2> /dev/null; [ $? = 2 ] || { echo "a word instead of the number of tests: NOT REFUSED"; bad=1; }
for n in 40 60; do SLOW=0.1 "$kit/on" "$claims" 72 $n > "$claims.said"; for p in part behind; do grep -q "^Bite.p_idle_$p: idle" "$claims.said" || { echo "a premise that none of $n tests meets, p_idle_$p: NOT TOLD"; bad=1; }; done; done
SLOW=0.1 "$kit/on" "$claims" 72 5 | grep -q '^Bite.p_idle_part: passed' || { echo "a premise that none of 5 tests meets, maybe by chance: TAKEN FOR IDLE"; bad=1; }
sed '/^Bite.p_FAILED_pool/d; $d' "$made/properties/faults/none/said" > "$made/properties/faults/dead"; echo '15 claims, 1 with another verdict than the one in the name' >> "$made/properties/faults/dead"
! heard '^Bite.p_FAILED_pool: passed' "$made/properties/faults/dead" || { echo "a run that dies before the claim: TAKEN FOR NOTICED"; bad=1; }
# All test programs share the compiled modules in MADE/harness. A program with
# another harness must not use them, and must not write into those that are in
# its folder from an earlier run.
s=$made/properties/faults/shared; rm -rf "$s"; mkdir -p "$s/harness"; cp "$here"/harness/*.hs "$s/harness/"; for x in Some Said; do echo '-- another text' >> "$s/harness/$x.hs"; done
shared() { for x in "$made"/harness/*/Some.o; do [ ! "$x" -ef "$s/TotalProps.o/Some.o" ] || { dirname "$x"; return; }; done; }
"$here/test.sh" "$s" TotalProps; r=$(shared); [ "$r" ] && x=$(cat "$r"/* | sha256sum) && "$here/test.sh" "$s" TotalProps "$s/harness" && [ ! "$(shared)" ] && [ "$x" = "$(cat "$r"/* | sha256sum)" ] && "$here/test.sh" "$s" TotalProps && [ "$(shared)" = "$r" ] ||
  { echo "the compiled harness, which all test programs share: NOT SHARED, or another one was written into it"; bad=1; }
# the next run would link this program again in any case, and also those of
# others.sh below
rm -f "$s/TotalProps"
# others.sh is used here only to compile: it ends its runs after 300 s times
# SLOW, which is too soon here for a program to start on a slow machine
late() { # WHAT SLOW MODULE FUNCTION ; the generation of changed functions is cut off, and the line for them has to say so
  o=$made/properties/faults/others.$3; mkdir -p "$o"; rm -f "$o/$3"; SLOW=0.0002 "$here/others.sh" "$o" "$3" > "$o/said" 2>&1; SLOW=$2 "$kit/on" "$o/$3" "$4" >> "$o/said" 2>&1; rm -f "$o/$3"
  tail -1 "$o/said" | grep -q "^$3.$4: .* or more in time, " || { echo "changed functions, $1: NOT TOLD; $(tail -1 "$o/said" | cut -c1-300)"; bad=1; }; }
late "few of them drawn in time" 0.0002 Total total
# the generation waits after half of its draws until its time is over
h=$made/properties/faults/late/harness; mkdir -p "$h"; cp "$here"/harness/*.hs "$h/"
change "$h/Others.hs" 'forM [1 .. 3000] (\i -> ' 'forM [1 .. 3000] (\i -> let { wait = getMonotonicTime >>= \u -> if i == 1500 && u <= start + 40 * slow then wait else pure () } in wait >> ' && { export HARNESS="$h"; late "half of them drawn in time" 0.02 Loops above; unset HARNESS; }
plant sizeBelow0 'resize: negative size' Some.hs 'max 0 ((s - 1) `div` k)' '(s - 1) `div` k'
plant endIsAnswer '^Bite.p_no_slow: FAILED, .*throws: not within' Check.hs 'Right Nothing -> Late (' 'Right Nothing -> Threw ('
plant memoryIsAnswer '^Bite.p_no_room: FAILED, .*throws: heap overflow' Check.hs 'Just (Late "not within the memory")' 'Just (Threw t)'
plant noPool '^Bite.p_FAILED_pool: passed' Some.hs 'shared k (Pool seed) new = frequency' 'shared k (Pool seed) new = if seed >= 0 then new else frequency'
plant partNeverMet '^Bite.p_idle_behind: passed' Check.hs 'b * 100 < a]' 'b < 0]'
plant noneEverMet '^Bite.p_idle_seldom: passed' Check.hs 'all (\(_, b, _) -> b == 0) ps' 'all (\(_, b, _) -> b < 0) ps'
plant undecidedIsMet '^Bite.p_idle_undecided: silent' Said.hs '[(isYes v, False)]' '[(isYes v || True, False)]'
plant unknownIsPassed '^Bite.p_silent_even: passed' Check.hs ', o > 0 ->' ', o == numTests x ->'
plant skippedEndsTheTest '^Bite.p_FAILED_beside: passed' Check.hs 'Right (Just Unknown) | skips w ->' 'Right (Just _) | skips w ->'
plant skippedIsSilent '^Bite.p_idle_untested: silent' Check.hs 'Unknown) | skips w ->' 'Unknown) | skips w, limit < 0 ->'
# a small program and its properties, in a separate kit: checks what others.sh
# prints about each of its functions
k=$made/properties/faults/kit; rm -rf "$k"; mkdir -p "$k/checked/properties" "$k/checked/programs"; for x in others.sh db.sh of.sh harness.sh harness Say.hs Said.hs; do cp -r "$here/$x" "$k/checked/properties/"; done; cp "$kit/on" "$k/checked/"; cp -r "$kit/../trusted" "$k/"
cat > "$k/checked/programs/Planted.hs" <<'P'
module Planted where

closed :: Int
closed = 5

plus
  :: Int -> Int
plus x = x + 1

class Called a
 where
  called :: a -> Int

instance Called Bool where
  called b = if b then 1 else 0

bare x = x + 2
P
printf 'module PlantedProps where\n\nimport Planted\nimport Say\n\np_closed :: Say\np_closed = is (closed > 2)\n\np_plusAtNone :: Say\np_plusAtNone = is (plus 0 == 1)\n\np_called :: Bool -> Say\np_called b = is (called b < 2 && bare 1 == (3 :: Int))\n' > "$k/checked/properties/PlantedProps.hs"
printf 'module Untrue where\n\nimport Numeric.Natural (Natural)\n\nsame :: [Natural] -> [Natural]\nsame xs = xs\n' > "$k/checked/programs/Untrue.hs"
printf 'module UntrueProps where\n\nimport Numeric.Natural (Natural)\nimport Say\nimport Untrue\n\np_same :: [Natural] -> Say\np_same xs = is (same xs == xs && xs /= [1, 0, 2])\n' > "$k/checked/properties/UntrueProps.hs"
for x in Planted Untrue; do MADE=$made "$k/checked/properties/others.sh" "$k/out" $x > "$k/$x.said" 2>&1; rm -f "$k/out/$x"; done
of_others() { # WHAT, MODULE, a pattern
  grep -q "^$2\.$3" "$k/$2.said" && echo "changed functions, $1: told" || { echo "changed functions, $1: NOT TOLD"; cut -c1-300 "$k/$2.said" | tail -5; bad=1; }; }
of_others "a constant, under a property without arguments" Planted 'closed: 6 changed functions, 2 that no property refuses: closed = [34] and not 5; closed = [34] and not 5$'
of_others "a function that such a property calls at one input" Planted 'plus: [0-9]* changed functions, [1-9][0-9]* that no property refuses: plus [^0]'
of_others "a method of a class" Planted 'called: NOT TRIED, it is a method of a class;'
of_others "one without a signature" Planted 'bare: NOT TRIED, it has no signature;'
of_others "a property that is false of the program at a small input" Untrue 'same: FAILED, a property refuses the program as it is: p_same: \[1, 0, 2\]: No$'
fi
[ "$1" != harness ] || { echo "faults of the harness: done"; exit $bad; }
f=$made/properties/faults/made; mkdir -p "$made/properties/faults"
of() { m=$1; low=$(echo "$m" | tr '[:upper:]' '[:lower:]')props; t=$f/trees/$low/antt; first=$("$here/wanted.sh" "${m}Props" | head -1); }
verdicts() { LIMIT=$1 MADE=$f python3 "$here/verdicts.py" "$m" "$made/properties/$m.said" 0; }
# a change that is planted in a module stands for what tree.sh would have made
# from a hand file
left() { "$kit/from.sh" "$f/trees/$low" modules > "$f/trees/$low/modules.sums"; }
# WHAT WORDS LIMIT ; checks the verdicts for the changed copy: each property,
# except those marked as not proved, has these words, and none has `proved`
told() {
  left; verdicts "$3" | grep -v '; not proved: ' > "$f/said"
  if [ -s "$f/said" ] && ! grep -q '; proved$' "$f/said" && ! grep -qv "$2" "$f/said"; then echo "$m, $1: told"; else echo "$m, $1: NOT TOLD"; cat "$f/said"; bad=1; fi; }
copy() { rm -rf "$f"; mkdir -p "$f/trees" "$f/tmp"; cp -r "$made/trees/$low" "$f/trees/"; for e in library plugin tools primitives.core zlib stamps; do ln -s "$made/$e" "$f/"; done
  # the project file has the path of the copy
  MADE=$f "$kit/project.sh" "$f/trees/$low"; }
# otherwise a refusal would say nothing about the fault
proved() { copy; verdicts > "$f/said"
  if ! grep -q '; proved$' "$f/said" || ! MADE=$f "$kit/prove.sh" "$low" >> "$f/said"; then echo "$m, the tree without a fault: NOT PROVED"; cat "$f/said"; bad=1; fi; }
# WHAT ; replaces the proof of the first property in Holds by a hole, by an
# axiom, or by the proof of `true ≡ true`, with as many arguments as the
# signature has
holds() {
  python3 -I - "$t/src/Holds.antt" "$first" "$1" <<'P' || { echo "$m, $1: NOT PLANTED"; bad=1; return 1; }
import re, sys
def parts(s, sep):
    out, depth, last = [], 0, 0
    for i, c in enumerate(s):
        depth += (c in '([{') - (c in ')]}')
        if not depth and s.startswith(sep, i): out.append(s[last:i]); last = i + len(sep)
    return out + [s[last:]]
f, n, what = sys.argv[1:]; s = open(f).read() + '\n\n'; at = s.index(f'pub {n}-holds :'); end = s.index('\n\n', at); sig, clause = s[at:end].split(f'\n{n}-holds ', 1); sig = sig.split('\nunfolding ')[0]
args = ' _' * sum(len(g[1:].split(' : ')[0].split()) if ' : ' in g else 1 for x in parts(' '.join(sig.split(' : ', 1)[1].split()), ' → ')[:-1] for g in (parts(x, ' ') if ' : ' in x else [x]))
new = f'{sig}\n{n}-holds = ?planted' if what == 'hole' else f'{sig}\n{n}-holds{args} = refl' if what == 'refl' else sig.replace(f'pub {n}-holds :', 'axiom planted :') + f'\n\n{sig}\n{n}-holds = planted'
open(f, 'w').write(s[:at] + new + s[end:])
P
}
# in a run from the test program this variable has the path of that program: the
# harness must not take that for a number of tests
export TESTS="${TESTS:-tests}"
of Numbers; "$kit/properties.sh" Numbers Total Tree > "$f.said" || { echo "the properties without a fault: NOT AS IT SHOULD BE; $(tail -1 "$f.said" | cut -c1-300)"; bad=1; }; proved
change "$t/src/Proved.antt" "$first-cannot-fail :" "$first-cannot-fail : ℕ →" && told "a theorem that AnTT refuses" 'NOT PROVED: AnTT refuses'
copy; holds hole && told "a hole in a proof" 'NOT PROVED'
copy; holds axiom && sed -i 's/"native-extensions"/"axioms": ["Deep.Holds.planted"], &/' "$t/antt-project.json" && told "an axiom in a proof" 'NOT PROVED: it assumes'
copy; change "$t/src/Proved.antt" "$first-cannot-fail :" "$first-may-fail :" && sed -i "s/^$first-cannot-fail /$first-may-fail /" "$t/src/Proved.antt" && told "a theorem of another name" 'NOT PROVED: the tree has another Stated.antt'
copy; change "$f/trees/$low/from.program" " $m.hs" "0 $m.hs" && told "a tree of another program" "NOT PROVED: the tree was made from another $m.hs"
# theorems that AnTT accepts, but that say less than the property or something
# else; `anew` states them again like stated.py
anew() { (cd "$t/.." && python3 "$here/stated.py" . write $("$here/wanted.sh" "${m}Props")); }
# WHAT WORDS WITHOUT ; this has to be the verdict on p_lessNaturalBack, and
# prove.sh has to print it too, unless WITHOUT is given; prove.sh also has to
# stop, since definitions.record has another condition
only() {
  anew; left; verdicts | grep -q "p_lessNaturalBack: .*; proved, under a condition: $2" && { [ "$3" ] || { MADE=$f "$kit/prove.sh" "$low" > "$f/said"; grep -q "CONDITIONAL: p_lessNaturalBack $2" "$f/said" && grep -q 'CHANGED: holds p_lessNaturalBack: ' "$f/said" && grep -q '^0 proved$' "$f/said"; }; } && echo "$m, $1: told" || { echo "$m, $1: NOT TOLD"; cat "$f/said"; bad=1; }; }
copy; change "$t/src/EqPLessNaturalBack.antt" 'p_lessNaturalBack_ok (x1, (x2, (x3, _))) = true' 'p_lessNaturalBack_ok (x1, (x2, (x3, _))) = leb x2 3' && only "a theorem about some arguments only" 'only where p_lessNaturalBack_ok (x1, (x2, (x3, _))) = leb x2 3'
of_bytes() { sed -i "s/^p_lessNaturalBack_type = nat /p_lessNaturalBack_type = byte /; /^pub p_lessNaturalBack-\(machine\|cannot-fail\) :/,/^p_lessNaturalBack-/s/(rel nat)\.is x1 /(rel byte).is x1 /" "$t/src/EqPLessNaturalBack.antt" "$t/src/Proved.antt"; grep -q '(rel byte)' "$t/src/Proved.antt" || { echo "$m, bytes: NOT PLANTED"; bad=1; }; }
copy; of_bytes; anew; told "a theorem about bytes, of a property about all numbers" 'NOT PROVED: AnTT refuses'
copy; of_bytes; echo 'p_lessNaturalBack_type = byte ⇒ nat ⇒ nat ⇒ to verdict_ty' >> "$f/trees/$low/hands/p_lessNaturalBack.antt"; only "the same, with the type by hand" 'for arguments of the codes byte ⇒ nat ⇒ nat ⇒ to verdict_ty, by hand, and not nat ⇒' prove.sh
copy; python3 -I - "$t/src/Proved.antt" <<'P' && { anew; told "a premise that nothing meets, as a parameter of the module" 'NOT PROVED: AnTT refuses'; }
import re, sys
f = sys.argv[1]; s = open(f).read(); head, rest = s.split('\n', 1); s = f'{head}\nmod Proved (given : ◌≡◌ {{A = ℕ}} 0 1) where\n{rest}'
s, k = re.subn(r"(?m)^(p_[\w']+-cannot-fail) (.*?) = .*$", r'\1 \2 = absurd (omega given)', s); assert k > 1; open(f, 'w').write(s)
P
copy; python3 -I - "$t/src/Proved.antt" <<'P' && { anew; told "the theorem of one property under the name of another" 'NOT PROVED: AnTT refuses'; }
import re, sys
f = sys.argv[1]; s = open(f).read(); s, k = re.subn(r"(?m)^pub p_lessIntBack-cannot-fail : .*\np_lessIntBack-cannot-fail .*\n", '', s); assert k == 1
s, k = re.subn(r"z`p_lessIntBack, ", '', s); assert k == 1; s = s.replace('z`p_wideBack,', 'z`p_wideBack, z`p_wideBack as z`p_lessIntBack,', 1)
x = re.search(r"(?m)^pub p_wideBack-cannot-fail : .*\np_wideBack-cannot-fail .*\n", s)[0]; open(f, 'w').write(s + '\n' + x.replace('p_wideBack-cannot-fail', 'p_lessIntBack-cannot-fail').replace('(program z`p_wideBack)', '(program z`p_lessIntBack)'))
P
copy; echo '-- newer' >> "$t/src/Holds.antt"; verdicts > "$f/said"; if grep -q 'NOT PROVED: .* left there: Holds.antt' "$f/said" && ! grep -q '; proved$' "$f/said"; then echo "$m, a proof that is changed only in the tree: told"; else echo "$m, a proof that is changed only in the tree: NOT TOLD"; cat "$f/said"; bad=1; fi
copy; told "AnTT stopped at a limit" 'no answer: AnTT met a limit' 0.01
# a proposition that is true and proved, but is not what the property says; and
# a Core that is not that of the program, which prove.sh notices by the text and
# AnTT by the proofs
while IFS='|' read -r w g a b; do of "$w"; [ "$w" = Numbers ] || proved
  copy; python3 -I - "$t/src/Says.antt" "$first" <<'P' && holds refl && told "a proposition that the property does not say" 'NOT PROVED: AnTT refuses'
import re, sys
f, n = sys.argv[1:]; s = open(f).read(); s, k = re.subn(rf'(?m)^({n}_says(?: [\w\']+)* =) .*(?:\n .*)*$', r'\1 true ≡ true', s); assert k == 1; open(f, 'w').write(s)
P
  "$kit/check.sh" "$f/trees/$low" Says | grep -q "$first-means" || { echo "$m: it was not $first-means that AnTT refused"; bad=1; }
  "$kit/check.sh" "$f/trees/$low" Holds | grep -q '^Holds.antt: [0-9]* declaration(s) admitted, 0 rejected' || { echo "$m: AnTT refuses the planted proof too, so it would refuse this in any case"; bad=1; }
  copy; python3 -I - "$t/src/Program.antt" "$g" "$a" "$b" <<'P' && told "another Core of $g" 'NOT PROVED: AnTT refuses'
import re, sys
f, g, a, b = sys.argv[1:]; s = open(f).read(); at = s.index(f'\nprogram {g} = '); end = s.index('\n', at + 1); l = s[at:end]; assert a in l; open(f, 'w').write(s[:at] + l.replace(a, b, 1) + s[end:])
P
  MADE=$f "$kit/prove.sh" "$low" > "$f/said"; grep -q 'Program.antt differs from what the linker writes now' "$f/said" && echo "$m, another Core of $g: told by prove.sh" || { echo "$m, another Core of $g: NOT TOLD by prove.sh"; bad=1; }
done <<'L'
Numbers|Numbers`closedLess|pos 7|pos 8
Total|Total`total|pos 0|pos 1
Tree|Tree`insert|field 5 {- < -}|field 4 {- <= -}
L
rm -rf "$f"; echo "faults of the properties: done"; exit $bad
