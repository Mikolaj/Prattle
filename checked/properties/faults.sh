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
  python3 -c 'import sys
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
  bite "$d" "$d/harness"; if heard "$2" "$d/said"; then echo "$1: noticed; $(tail -1 "$d/said")"
  else echo "$1: NOT NOTICED, without the words $2; $(tail -1 "$d/said" | cut -c1-300)"; bad=1; fi
}
if [ "$1" != proofs ]; then
bite "$made/properties/faults/none" "$here/harness" || { echo "the harness without a fault: NOT AS IT SHOULD BE; $(tail -1 "$made/properties/faults/none/said" | cut -c1-300)"; bad=1; }
claims=$made/properties/faults/none/BiteProps
SLOW=0.1 "$kit/on" "$claims" | grep -q '^Bite.p_no_slow: no answer, not within 2 s' || { echo "a tenth of the time, set by SLOW: NOT HEEDED"; bad=1; }
"$kit/on" "$claims" 72 many 2> /dev/null; [ $? = 2 ] || { echo "a word instead of the number of tests: NOT REFUSED"; bad=1; }
SLOW=0.1 "$kit/on" "$claims" 72 40 | grep -q '^Bite.p_idle_part: idle' || { echo "a premise that none of 40 tests meets: NOT TOLD"; bad=1; }
sed '/^Bite.p_FAILED_pool/d; $d' "$made/properties/faults/none/said" > "$made/properties/faults/dead"; echo '15 claims, 1 with another verdict than the one in the name' >> "$made/properties/faults/dead"
! heard '^Bite.p_FAILED_pool: passed' "$made/properties/faults/dead" || { echo "a run that dies before the claim: TAKEN FOR NOTICED"; bad=1; }
o=$made/properties/faults/others; SLOW=0.0002 "$here/others.sh" "$o" Total > "$o.said" 2>&1; grep -q '^Total.total: .* or more in time, ' "$o.said" || { echo "changed functions that were not all drawn in time: NOT TOLD; $(tail -1 "$o.said")"; bad=1; }
plant sizeBelow0 'resize: negative size' Some.hs 'max 0 ((s - 1) `div` k)' '(s - 1) `div` k'
plant endIsAnswer '^Bite.p_no_slow: FAILED, .*throws: not within' Check.hs 'Right Nothing -> Late (' 'Right Nothing -> Threw ('
plant memoryIsAnswer '^Bite.p_no_room: FAILED, .*throws: heap overflow' Check.hs 'Just (Late "not within the memory")' 'Just (Threw t)'
plant noPool '^Bite.p_FAILED_pool: passed' Some.hs 'shared k (Pool seed) new = frequency' 'shared k (Pool seed) new = if seed >= 0 then new else frequency'
plant partNeverMet '^Bite.p_idle_part: passed' Check.hs 'b * 100 < a]' 'b < 0]'
fi
[ "$1" != harness ] || { echo "faults of the harness: done"; exit $bad; }
f=$made/properties/faults/made; mkdir -p "$made/properties/faults"
of() { m=$1; low=$(echo "$m" | tr '[:upper:]' '[:lower:]')props; t=$f/trees/$low/antt; first=$("$here/wanted.sh" "${m}Props" | head -1); }
verdicts() { LIMIT=$1 MADE=$f python3 "$here/verdicts.py" "$m" "$made/properties/$m.said" 0; }
# WHAT WORDS LIMIT ; checks the verdicts for the changed copy: each property,
# except those marked as not proved, has these words, and none has `proved`
told() {
  verdicts "$3" | grep -v '; not proved: ' > "$f/said"
  if [ -s "$f/said" ] && ! grep -q '; proved$' "$f/said" && ! grep -qv "$2" "$f/said"; then echo "$m, $1: told"; else echo "$m, $1: NOT TOLD"; cat "$f/said"; bad=1; fi; }
copy() { rm -rf "$f"; mkdir -p "$f/trees" "$f/tmp"; cp -r "$made/trees/$low" "$f/trees/"; for e in library tools primitives.core zlib; do ln -s "$made/$e" "$f/"; done
  # the project file has the path of the copy
  MADE=$f "$kit/project.sh" "$f/trees/$low"; }
# otherwise a refusal would say nothing about the fault
proved() { copy; verdicts > "$f/said"
  if ! grep -q '; proved$' "$f/said" || ! MADE=$f "$kit/prove.sh" "$low" >> "$f/said"; then echo "$m, the tree without a fault: NOT PROVED"; cat "$f/said"; bad=1; fi; }
# WHAT ; replaces the proof of the first property in Holds by a hole, by an
# axiom, or by the proof of `true ≡ true`, with as many arguments as the
# signature has
holds() {
  python3 - "$t/src/Holds.antt" "$first" "$1" <<'P' || { echo "$m, $1: NOT PLANTED"; bad=1; return 1; }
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
copy; change "$t/src/Proved.antt" "$first-cannot-fail :" "$first-may-fail :" && sed -i "s/^$first-cannot-fail /$first-may-fail /" "$t/src/Proved.antt" && { verdicts | grep -q "\.$first: .*NOT PROVED: its theorem is not there" && echo "$m, a theorem of another name: told" || { echo "$m, a theorem of another name: NOT TOLD"; bad=1; }; }
copy; echo '-- changed' >> "$f/trees/$low/source/$m.hs" && told "a tree of another program" "NOT PROVED: the tree was made from another $m.hs"
copy; told "AnTT stopped at a limit" 'no answer: AnTT met a limit' 0.01
# a proposition that is true and proved, but is not what the property says; and
# a Core that is not that of the program, which prove.sh notices by the text and
# AnTT by the proofs
while IFS='|' read -r w g a b; do of "$w"; [ "$w" = Numbers ] || proved
  copy; python3 - "$t/src/Says.antt" "$first" <<'P' && holds refl && told "a proposition that the property does not say" 'NOT PROVED: AnTT refuses'
import re, sys
f, n = sys.argv[1:]; s = open(f).read(); s, k = re.subn(rf'(?m)^({n}_says(?: [\w\']+)* =) .*(?:\n .*)*$', r'\1 true ≡ true', s); assert k == 1; open(f, 'w').write(s)
P
  "$kit/check.sh" "$f/trees/$low" Says | grep -q "$first-means" || { echo "$m: it was not $first-means that AnTT refused"; bad=1; }
  "$kit/check.sh" "$f/trees/$low" Holds | grep -q '^Holds.antt: [0-9]* declaration(s) admitted, 0 rejected' || { echo "$m: AnTT refuses the planted proof too, so it would refuse this in any case"; bad=1; }
  copy; python3 - "$t/src/Program.antt" "$g" "$a" "$b" <<'P' && told "another Core of $g" 'NOT PROVED: AnTT refuses'
import re, sys
f, g, a, b = sys.argv[1:]; s = open(f).read(); at = s.index(f'\nprogram {g} = '); end = s.index('\n', at + 1); l = s[at:end]; assert a in l; open(f, 'w').write(s[:at] + l.replace(a, b, 1) + s[end:])
P
  MADE=$f "$kit/prove.sh" "$low" > "$f/said"; grep -q 'Program.antt is another one than the linker and shapes.py write now' "$f/said" && echo "$m, another Core of $g: told by prove.sh" || { echo "$m, another Core of $g: NOT TOLD by prove.sh"; bad=1; }
done <<'L'
Numbers|Numbers`closedLess|pos 7|pos 8
Total|Total`total|pos 0|pos 1
Tree|Tree`insert|field 5 {- < -}|field 4 {- <= -}
L
rm -rf "$f"; echo "faults of the properties: done"; exit $bad
