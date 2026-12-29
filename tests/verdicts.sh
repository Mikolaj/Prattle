#!/bin/sh
# usage: tests/verdicts.sh ; runs checked/properties.sh in a small kit under
# MADE, whose compiler, test programs and AnTT are scripts of one line. It
# checks that nothing passes there that was not tried: a run that dies, that is
# cut off or that never began, a tree of other texts, and a mark that excuses
# another failure than the one that it is about.
kit=${KIT:-$(cd "$(dirname "$0")/.." && pwd)}; MADE=${MADE:-$kit/made}; mkdir -p "$MADE"; k=$(cd "$MADE" && pwd)/verdicts; bad=0; rm -rf "$k"; p=$k/kit/checked/properties; mkdir -p "$p/wrong" "$p/tree" "$k/kit/trusted" "$k/kit/checked/programs" "$k/kit/checked/tree" "$k/kit/checked/library" "$k/kit/checked/proofs/oneprops"; cd "$k/kit" || exit 2
export MADE="$k/made" ANTT="$k/antt" CPUS="${CPUS:-0}" LIMIT=60 TESTS=tests; unset SLOW SEED COUNT PROPERTIES_OUT ROWS HARNESS; t=$MADE/trees/oneprops; tab=$(printf '\t'); mkdir -p "$t/antt/src" "$t/source"
script() { printf '#!/bin/sh\n%s\n' "$2" > "$1"; chmod +x "$1"; }
cp "$kit/checked/properties.sh" "$kit/checked/on" "$kit/checked/from.sh" "$kit/checked/names.py" "$kit/checked/codes.py" checked/; for x in verdicts.py stated.py wrong.py of.sh wanted.sh texts.sh kinds.sh; do cp "$kit/checked/properties/$x" "$p/"; done
script make.sh '[ "$*" = "same tools plugin library primitives check" ] || exit 2; [ ! -f stale ] || { echo "the step plugin is out of date"; exit 1; }'; : > checked/cases.list; echo core > checked/core.sh; mkdir -p "$MADE/stamps" "$t/build"; echo stamp > "$MADE/stamps/plugin"
script "$p/test.sh" '[ ! -f die ] || kill -KILL $PPID; [ ! -f refuse ] || { echo "STOP: no QuickCheck"; exit 1; }; cp program "$1/$2"'; script "$p/others.sh" '[ ! -f nothing ] || { echo "FileNotFoundError: One.hs"; exit 1; }; echo f > "$1/$2.names"; : > "$1/$2.left"; . ./other'
script "$ANTT" 'cat "'"$k"'/report"; exit $(cat "'"$k"'/code")'; echo 0 > "$k/code"
antt() { printf '{"trust": {"assumed": []}, "declarations": [{"name": "p_b-cannot-fail", "status": "%s", "assumed": false, "depends_on_holes": []}, {"name": "p_b-stated", "status": "%s", "assumed": false, "depends_on_holes": []}]}\n' "$1" "$1" > "$k/report"; }; antt admitted
props() { printf '%s\nmodule OneProps where\n\n-- not proved: not attempted yet\n%s\np_a :: a -> Say\n\np_b :: Say\n' "$1" "${2:---}" > "$p/OneProps.hs"; cp "$p/OneProps.hs" "$t/source/"; [ ! -f "$t/from.program" ] || checked/from.sh "$t" "$p/OneProps.hs" > "$t/from.program" 2> /dev/null; }; props '-- | One.'
echo 'module One where { f = 1; g = (f); h = f.g 10.5 0.5 5 (M.f <> f) }' > checked/programs/One.hs; echo 'one' > "$p/Say.hs"; echo 'two' > "$p/Said.hs"; echo machine > trusted/Machine.antt; echo mono > checked/tree/Mono.antt; echo '-- by hand: List`none' > checked/library/none.antt; echo holds > checked/proofs/oneprops/Holds.antt; echo laws > "$p/tree/Laws.antt"
: > checked/proofs.list; : > "$p/without.list"; : > "$p/wrong/without.list"; printf 'two\tf = 1\tf = 2\nfree\tf = 1\tf = 3\tpasses: a free choice\n' > "$p/wrong/One.txt"
printf '{"core": {"z`p_b": "(lam (var 0))"}, "calls": {"z`p_b": []}, "library": [], "modules": {"OneProps": "z", "Say": "Say"}, "raw": {}, "roots": ["z`p_b"]}' > "$t/build/linked.json"; touch "$t/build/One.core" "$t/build/Two.core" "$t/build/OneProps.core" "$t/build/Say.core"
printf '(sig `p_b (-> (c GHC.Internal.Bignum.Natural:Natural) (c Say:Verdict)))\n' > "$t/build/OneProps.types"; echo '(data Say:Verdict () (No plain ()) (Unknown plain ()) (Yes plain ()))' > "$t/build/Say.types"
# WHAT THE THEOREM SAYS, and its `ok`, by default true ; makes the tree, from
# the current texts
tree() {
  cp trusted/Machine.antt "$t/antt/src/"; cp "$p/Say.hs" "$p/Said.hs" checked/programs/One.hs "$t/source/"; checked/from.sh "$t" $("$p/texts.sh" OneProps) > "$t/from.hands"; checked/from.sh "$t" "$p/OneProps.hs" > "$t/from.program" 2> /dev/null; printf 'pub p_b-cannot-fail : (x : A)\n  → %s\n' "$1" > "$t/antt/src/Proved.antt"
  printf -- '-- z`p_b: printed by skeleton.py\nabbrev pub p_b_ok : Args p_b_type → Bool\np_b_ok (x1, _) = %s\n' "${2:-true}" > "$t/antt/src/EqPB.antt"; python3 "$p/stated.py" "$t" write p_b; checked/from.sh "$t" modules > "$t/modules.sums"; touch "$t/finished"; }; tree C
program() { script program "$1"; }; fine='echo "tests: p_a at Int, p_a at Rough, p_b"; echo "One.p_a at Int: passed, 5 tests"; echo "One.p_a at Rough: passed, 5 tests"; echo "One.p_b: passed, 5 tests"'; program "$fine"
# WHAT, 0 or 1, PATTERN, COMMAND.. ; the command has to end with this status and
# print this
say() {
  what=$1 want=$2 words=$3; shift 3; "$@" > said 2>&1 < /dev/null; code=$?
  if [ $code = "$want" ] && grep -q -- "$words" said; then echo "$what: as it should be"; else bad=1; echo "NOT AS IT SHOULD BE: $what"; tail -6 said; fi; }
rows() { ROWS=1 checked/properties.sh "$@"; }; not() { ! grep -q -- "$2" said; [ $? = 0 ] && echo "$1: as it should be" || { bad=1; echo "NOT AS IT SHOULD BE: $1"; }; }

say "a module" 0 '^2 properties, 1 proved, 0 proved under a condition, 1 not proved, with the reason, 0 not as expected' checked/properties.sh One
sed 's/OneProps/One_1Props/' "$p/OneProps.hs" > "$p/One_1Props.hs"; program "$(echo "$fine" | sed 's/One\./One_1./g')"; say "a module with other signs than letters in its name" 1 '^2 properties, 0 proved, 0 proved under a condition, 1 not proved, with the reason, 1 not as expected' checked/properties.sh One_1; rm "$p/One_1Props.hs"; program "$fine"
say "a row for a property and not for each type" 0 "^property${tab}One.p_a${tab}passed${tab}at Int: passed, 5 tests; at Rough: passed, 5 tests\$" rows One
props '-- | One.' '-- no answer: it is slow'; program 'echo "tests: p_a at Int, p_a at Rough, p_b"; echo "One.p_a at Int: no answer, slow"; echo "One.p_a at Rough: no answer, slow"; echo "One.p_b: passed, 5 tests"; exit 3'; say "a property whose mark expects that it has no answer" 0 "One.p_a${tab}none${tab}.*${tab}expected: it is slow\$" rows One; props '-- | One.'
program 'echo "tests: p_a at Int, p_a at Rough, p_b"; echo "One.p_a at Int: passed, 5 tests"; exit 124'; say "a run that is cut off between the types of a property" 0 "One.p_a${tab}none${tab}at Int: passed, 5 tests; at Rough: no answer, the run of the module was out of time" rows One; say "the count of a run that is cut off" 1 ', 2 not as expected' checked/properties.sh One
program 'echo "OneProps: Prelude.read: no parse"; exit 1'; say "a test program that dies before its first line" 0 "One.p_b${tab}failed${tab}FAILED, the test program ended before it, exit 1: OneProps: Prelude.read" rows One
program 'echo "OneProps: out of memory (requested 1 bytes)"; exit 1'; say "a test program that has no memory" 0 "One.p_b${tab}none${tab}no answer, the run of the module was out of memory" rows One; program true; say "a test program that prints nothing" 0 "One.p_b${tab}failed${tab}FAILED, .*it printed nothing" rows One; program "$fine"
touch refuse; say "a module that GHC refuses, under the names that it always has" 0 "^property${tab}One.p_a${tab}failed${tab}FAILED, GHC refuses the module: STOP: no QuickCheck" rows One; not "no other name has a row" "^property${tab}One$tab"; rm refuse
touch die; say "a part of the run that is killed" 1 'STOP: these runs did not finish, so no verdict counts: test One$' rows One; not "it does not count its rows" 'rows of'; say "a wrong version that is killed" 1 'STOP: .*: wrong One 1' rows wrong One; rm die
# what the tests say of p_a at each of its types
two() { program 'echo "tests: p_a at Int, p_a at Rough, p_b"; echo "One.p_a at Int: '"$1"'"; echo "One.p_a at Rough: '"$2"'"; echo "One.p_b: passed, 5 tests"; exit 3'; }
props '-- | One.' '-- refuted: it is false'; two "FAILED, after 1 tests: No" "FAILED, after 1 tests: No"; say "a property whose mark says that it is false" 0 "One.p_a${tab}failed${tab}.*${tab}expected: it is false\$" rows One
two "passed, 5 tests" "FAILED, after 1 tests: No"; say "a property that is false only at one of its types" 0 "One.p_a${tab}failed${tab}.*${tab}expected: it is false\$" rows One; say "the count for such a property" 0 ', 0 not as expected' checked/properties.sh One
program "$fine"; say "tests that do not show that a property is false" 0 "One.p_a${tab}failed${tab}at Int: passed, 5 tests; at Rough: passed, 5 tests; but its mark says that the tests show it to be false\$" rows One; say "the count of these tests" 1 ', 2 not as expected' checked/properties.sh One
program 'echo "tests: p_a at Int, p_a at Rough, p_b"; echo "One.p_b: passed, 5 tests"; exit 139'; say "a run that dies before the property is not excused by that mark" 0 "One.p_a${tab}failed${tab}[^$tab]*exit 139[^$tab]*\$" rows One; say "the count of a run that dies" 1 ', 2 not as expected' checked/properties.sh One
touch refuse; say "nor is a module that GHC refuses" 0 "One.p_a${tab}failed${tab}[^$tab]*GHC refuses the module[^$tab]*\$" rows One; rm refuse
slow='-- no answer: it is slow'; props '-- | One.' "$slow"; program "$fine"; say "tests that have an answer, against their mark" 0 "One.p_a${tab}failed${tab}at Int: passed, 5 tests; at Rough: passed, 5 tests; but its mark says that its tests have no answer\$" rows One; say "the count of tests that have an answer" 1 ', 2 not as expected' checked/properties.sh One
props '-- | One.' "-- refuted: it is false
$slow"; two "passed, 5 tests" "FAILED, after 1 tests: No"; say "two marks of which one is right" 0 "One.p_a${tab}failed${tab}[^$tab]*; but its mark says that its tests have no answer\$" rows One; say "with the count of the other" 1 ', 1 not as expected' checked/properties.sh One
props '-- | One.' "$slow"; program 'echo "tests: p_a at Int, p_a at Rough, p_b"; exit 137'; say "a run that is killed at the property that is marked as slow" 0 "One.p_a${tab}none${tab}[^$tab]*${tab}expected: it is slow\$" rows One; say "the count with the property after it" 1 ', 1 not as expected' checked/properties.sh One
program 'exit 124'; say "a run that never reached its first line" 0 "One.p_a${tab}none${tab}[^$tab]*out of time\$" rows One
props '-- | One.'; sed -i "s/^p_b ::/$slow\n&/" "$p/OneProps.hs" "$t/source/OneProps.hs"; program 'echo "tests: p_a at Int, p_a at Rough, p_b"; echo "One.p_a at Int: passed, 5 tests"; exit 137'; say "a property marked as slow that the run did not reach" 0 "One.p_b${tab}none${tab}[^$tab]*out of memory\$" rows One; say "the count of both properties" 1 ', 2 not as expected' checked/properties.sh One
props '-- | One.' '-- no answer: it is slow'; two "passed, 5 tests" "no answer, slow"; say "a property that is slow only at one of its types" 0 ', 0 not as expected' checked/properties.sh One
props '-- | One.'; sed -i 's/^p_a ::/p_a, p_c ::/' "$p/OneProps.hs"; program 'echo "tests: p_b"; echo "One.p_b: passed, 5 tests"'; say "a signature that is not recognised" 0 "^property${tab}One.p_a${tab}failed${tab}it has no line .p_a ::., so it is not tested\$" rows One
printf 'module OneProps (p_a, helper, prop_b, prop_c, prop_d) where\n\np_a :: Natural -> Say\np_a n = helper n\n\nhelper :: Natural -> Say\nhelper n = is (n == n)\n\n-- | More than prop_b\nprop_b :: Natural -> Say\nprop_b n = is (n < 1)\n\nprop_c, prop_d\n  :: Natural\n  -> Say\nprop_c n = prop_d n\nprop_d n =\n  prop_c n\n' > "$p/OneProps.hs"; program 'echo "tests: p_a"; echo "One.p_a: passed, 5 tests"'
for n in b c d; do say "a property under another name, prop_$n" 0 "^property${tab}One.prop_$n${tab}failed${tab}it gives a Say, and is neither called p_.. nor used by a property, so it is not tested\$" rows One; done; not "a helper has no row" "One.helper"; say "the count with these names" 1 '^1 properties, .* 4 not as expected' checked/properties.sh One
printf 'module OneProps where\n\np_a :: Natural -> Say\np_a n = helper n\n\nhelper :: Natural -> Say\nhelper n = is (n > 1) ==> is True -- not ==> this\n\np_c :: Natural -> Say\np_c n = "a ==> b" .: is (n > 1) ==> helper n\n' > "$p/OneProps.hs"; program 'echo "tests: p_a, p_c"; echo "One.p_a: passed, 5 tests"; echo "One.p_c: passed, 5 tests, premise met in 3 of 5, 2 of 3"'
say "a property with two premises, one in a helper" 0 "^property${tab}One.p_c${tab}failed${tab}idle, it has 2 premises, .*; passed, 5 tests, premise met in 3 of 5, 2 of 3\$" rows One; say "a property with one premise, which no test met" 0 "^property${tab}One.p_a${tab}failed${tab}idle, no test met its premise; 5 tests\$" rows One
cat > "$p/OneProps.hs" <<'H'
module OneProps where

p_a :: Natural -> Say
p_a n = if n == 77 then is (f n < 1) else is True

p_b :: Natural -> Say
p_b n = case f n of { Just _ -> is True; Nothing -> is False }

p_c :: [Natural] -> Say
p_c ns = case g ns of
  [] -> is True
  n : _ ->
    is (n < 7)

p_d :: Natural -> Say
p_d n = if f n then is True else is False

p_e :: [Natural] -> Say
p_e ns = case g "of" ns of [] -> is True
                           n : _ -> is (n < 7)

p_f :: [Natural] -> Say
p_f ns = case g ns of [] -> is True; n : _ -> is (n < 7)

p_g :: Natural -> Say
p_g n = if | n > 7 || n < 3 -> is True
           | otherwise -> is (f n < 1)

p_h :: Natural -> Say
p_h n = if n > 7 then is False else if n > 5 then is True else is (f n < 1)

p_i :: Natural -> Say
p_i n = if f n then (if n > 5 then is True else is False) else is (n < 7)

p_j :: Natural -> Say
p_j n = case f n of Just _ -> is True; Nothing -> is False

p_k :: [Natural] -> Say
p_k = \case
  [] -> is True
  n : _ -> is (n < 7)

p_l :: Maybe Natural -> Say
p_l = \case Just _ -> is True; Nothing -> is False
H
program 'echo "tests: p_a, p_b, p_c, p_d, p_e, p_f, p_g, p_h, p_i, p_j, p_k, p_l"; for x in a b c d e f g h i j k l; do echo "One.p_$x: passed, 5 tests"; done'
for x in a c e f g h k; do say "a premise written as an arm that is true, in p_$x" 0 "^property${tab}One.p_$x${tab}passed${tab}passed, 5 tests; note: it has an arm .is True." rows One; done; for x in b d i j l; do not "an answer of yes or no in two arms, in p_$x" "One.p_$x$tab.*note"; done; say "the note in the output for a reader" 1 '^One.p_a: passed, 5 tests; note: it has an arm .is True.' checked/properties.sh One
cat > "$p/OneProps.hs" <<'H'
module OneProps where

p_a :: Natural -> Say
p_a n = if even n then when_ (n < 100) True else when_ (n < 0) False

p_b :: Char -> Say
p_b x' = is (x' == '"') ==> is (x' /= 'a') /\ (is False ==> is (x' == '"'))

p_c :: Natural -> Say
p_c x = x `under` 3 /\ x `under` 4

p_d :: Natural -> Say
p_d x = is (x > 1) ==> is (x > 0)

p_e :: Natural -> Say
p_e x = x ~> 1

p_f :: Bool -> Bool -> Bool -> Bool -> Say
p_f a b c d = imp a (imp b c) /\ imp d c
  where imp s t = is s ==> is t

p_g :: Natural -> Say
p_g x = let big = is (x > 1) ==> is (x > 0); both = big /\ (x <= x) in both /\ both

p_h :: Natural -> Say
p_h x = big 2 /\ is (x <= x)
  where
    big :: Natural -> Say
    big n
      | n == 0 = is True
      | otherwise = is (x > 1) ==> is (x + least >= least)
    least = 0

when_ a b = is a ==> is b
n `under` k = is (n < k) ==> is True
x ~> y = is (x > y) ==> is (x > 0)
H
met='5 tests, premise met in 3 of 5'; program "echo 'tests: p_a, p_b, p_c, p_d, p_e, p_f, p_g, p_h'; for n in a b c d e f g h; do echo \"One.p_\$n: passed, $met\"; done"
for n in a b c; do say "two premises, by a helper used twice, beside a quote as a character, by a helper between its arguments: p_$n" 0 "^property${tab}One.p_$n${tab}failed${tab}idle, it has 2 premises, .*; passed, $met\$" rows One; done; for n in f:3 g:2; do say "more premises, by a function inside that is used more than once: p_${n%:*}" 0 "^property${tab}One.p_${n%:*}${tab}failed${tab}idle, it has ${n#*:} premises, .*; passed, $met\$" rows One; done
for n in d e h; do say "one premise, beside a helper that begins with its variable, by that helper, and by a function inside that is used once: p_$n" 0 "^property${tab}One.p_$n${tab}passed${tab}passed, $met\$" rows One; done

printf 'module OneProps where\n\nprop_a :: Say\n' > "$p/OneProps.hs"; touch refuse; say "a module without a recognised property" 0 "^property${tab}One.none${tab}failed${tab}no property is recognised in OneProps.hs: GHC refuses the module" rows One; rm refuse
printf 'module OneProps where\n\n-- no answer: it is slow\np_heapOrder :: Say\n' > "$p/OneProps.hs"; program 'echo "tests: p_heapOrder"; echo "OneProps: Prelude.head: empty list"; exit 1'; say "a name with heap in it is no lack of memory" 0 "One.p_heapOrder${tab}failed${tab}FAILED, the test program ended before it, exit 1[^$tab]*\$" rows One
say "the same name under a wrong version" 0 "One.free${tab}failed${tab}the test program ends with 1: [^$tab]*\$" rows wrong One; props '-- | One.'; program "$fine"
echo 'no report' > "$k/report"; echo 124 > "$k/code"; say "AnTT out of time" 1 'NOT AS EXPECTED; no answer: AnTT met a limit' checked/properties.sh One; echo 0 > "$k/code"; echo '{"trust": {}}' > "$k/report"; say "a report of another form" 1 'STOP: .*: test One$' rows One; antt rejected; say "a theorem that AnTT refuses" 0 "One.p_b${tab}failed${tab}NOT PROVED: its theorem is rejected" rows One; antt admitted
rm "$t/finished"; say "a tree that make.sh did not finish" 1 'NOT PROVED: make.sh did not finish this tree' checked/properties.sh One; tree C
echo other > trusted/Machine.antt; say "a tree of another machine" 0 'NOT PROVED: the tree has another Machine.antt than the kit' rows One; echo machine > trusted/Machine.antt; echo more >> checked/proofs/oneprops/Holds.antt; say "a tree made from other handwritten files" 0 'NOT PROVED: the tree was made from other handwritten files' rows One; tree C
mv checked/proofs/oneprops/Holds.antt checked/proofs/oneprops/Held.antt; say "a handwritten file under another name" 0 'NOT PROVED: the tree was made from other handwritten files' rows One; mv checked/proofs/oneprops/Held.antt checked/proofs/oneprops/Holds.antt
echo 'module Two where' > checked/programs/Two.hs; say "a program of which one more module has changed" 0 'NOT PROVED: the tree was made from another Two.hs than the current one' rows One; rm checked/programs/Two.hs; touch stale; say "a library of another printer" 0 'NOT PROVED: the step plugin is out of date' rows One; rm stale; echo other > "$MADE/stamps/plugin"; say "a tree of another printer" 0 'NOT PROVED: the tree was made from another plugin than the current one' rows One; echo stamp > "$MADE/stamps/plugin"
condition() { say "a theorem $1" 0 "One.p_b${tab}passed${tab}CONDITIONAL: $2\$" rows One; say "it is counted separately" 0 '^2 properties, 0 proved, 1 proved under a condition, 1 not proved' checked/properties.sh One; tree C; }
tree 'OrdLaws x → C'; condition "that asks for the laws of an order" 'for an order that obeys the laws'
tree C 'ltb x1 3'; condition "about some arguments only" 'only where p_b_ok (x1, _) = ltb x1 3'
echo 'oneprops p_b NO CASE: nobody found one' > checked/cases.list; condition "whose premises have not been shown to hold at once" 'NO CASE: nobody found one'; : > checked/cases.list
echo '-- by hand' >> "$t/antt/src/Stated.antt"; say "a statement that stated.py does not write" 0 'NOT PROVED: the tree has another Stated.antt' rows One; tree C; echo > "$t/antt/src/Proved.antt"; python3 "$p/stated.py" "$t" write p_b; checked/from.sh "$t" modules > "$t/modules.sums"; say "a property without a theorem" 0 'NOT PROVED: its theorem is not there' rows One; tree C
echo '-- filled' >> "$t/antt/src/EqPB.antt"; say "a module that is changed only in the tree" 0 'NOT PROVED: the modules of the tree are not those that make.sh left there: EqPB.antt' rows One; tree C; echo mine > "$t/antt/src/Helper.antt"; say "a module that only the tree has" 0 'NOT PROVED: .* left there: Helper.antt' rows One; rm "$t/antt/src/Helper.antt"
echo 'module Two where' > checked/programs/Two.hs; say "a program without properties" 1 'Two.none: no properties; NOT AS EXPECTED' checked/properties.sh; echo 'Two | a reason' > "$p/without.list"; say "a program without properties, with a reason" 0 "Two.none${tab}failed${tab}no properties${tab}expected: a reason\$" rows

program 'echo "tests: p_b"; echo "One.p_b: FAILED, after 1 tests: No"; exit 3'; say "a wrong version" 0 "^wrong${tab}One.two${tab}passed${tab}noticed by p_b\$" rows wrong One; program "$fine"; say "a wrong version that passes" 0 "One.two${tab}failed${tab}PASSES ALL\$" rows wrong One; say "a wrong version that may pass" 0 "One.free${tab}failed${tab}PASSES ALL${tab}expected: a free choice\$" rows wrong One; ls "$MADE/properties/wrong/One.2" > said; not "the test program of a wrong version is gone once it has run" '^OneProps$'
program 'echo "OneProps: no parse"; exit 1'; say "a wrong version whose test program dies" 0 "One.free${tab}failed${tab}the test program ends with 1: OneProps: no parse\$" rows wrong One; program 'exit 124'; say "a wrong version that is out of time" 0 "One.free${tab}none${tab}no answer, the runs are out of time or memory\$" rows wrong One; program "$fine"
cp "$p/wrong/One.txt" .; printf 'last\tf = 1\tf = 4' > "$p/wrong/One.txt"; say "a last line without a line end" 0 "One.last${tab}failed${tab}PASSES ALL" rows wrong One; : > "$p/wrong/One.txt"; say "an empty file of wrong versions" 1 'One.none: no wrong versions; NOT AS EXPECTED' checked/properties.sh wrong
printf 'name\t@1:f\tg\nbracket\t@1:{\t{ g = 1;\ntwo\t@1:{ f\t{ g\nglued\t@1:(f\tg\n' > "$p/wrong/One.txt"; say "a place that is one name, or one bracket" 0 "One.bracket${tab}failed${tab}PASSES ALL" rows wrong One; say "a place that is two words" 0 "One.two${tab}failed${tab}no such place in the program: .*is not one name, number, operator or bracket\$" rows wrong One; say "a place that is a bracket and a name" 0 "One.glued${tab}failed${tab}no such place in the program: .*is not one name" rows wrong One
place() { printf 'place\t@1:%s\tNEW\n' "$1" > "$p/wrong/One.txt"; say "a place that is ${3:-one word}, $1" 0 "One.place${tab}failed${tab}${4:-PASSES ALL}" rows wrong One; [ "$4" ] || if grep -qF -- "$2" "$MADE/properties/wrong/One.1/One.hs"; then echo "the place that is changed, $1: as it should be"; else bad=1; echo "NOT AS IT SHOULD BE: the place that is changed, $1"; fi; }
place 0.5 'f.g 10.5 NEW 5 ('; place 5 '10.5 0.5 NEW ('; place M.f '(NEW <> f)'; place f 'where { NEW = 1'; place '<>' '(M.f NEW f)'; place . 'fNEWg'; place 'f.g' '' "three words" 'no such place in the program: .*is not one name'; place 10 '' "a part of a number" 'no such place in the program: .*line 1 has no 10'
mv One.txt "$p/wrong/"
mv "$p/wrong/One.txt" .; say "a module without wrong versions" 1 'One.none: no wrong versions; NOT AS EXPECTED' checked/properties.sh wrong; echo 'One | a reason' > "$p/wrong/without.list"; say "a module without wrong versions, with a reason" 0 'One.none: no wrong versions; as expected: a reason' checked/properties.sh wrong; mv One.txt "$p/wrong/"

other() { printf '%s\n' "$1" > other; }; none='echo "One.f: 3 changed functions, 0 that no property refuses"'; props '-- fixed: f: it is a sum'; other "$none"; say "changed functions" 0 "^changed${tab}One.f${tab}passed$tab.*one right answer: it is a sum\$" rows others One
props '-- | One.'; other "$none"; say "a function that is fixed without a reason" 0 "One.f${tab}failed${tab}the properties may fix it completely, and no line says why[^$tab]*\$" rows others One
props '-- fixed: f: it is a sum
-- free up to 2: f: it is free'; other 'echo "One.f: 3 changed functions, 2 that no property refuses: f 1 = 2 and not 1"'; say "a line that says fixed of what is free" 0 "One.f${tab}failed${tab}a line .fixed. says[^$tab]*\$" rows others One
props "-- free up to 2: f: it is free"; other "$none"; say "a line that says free of what is not" 0 "One.f${tab}failed${tab}a line .free. says[^$tab]*\$" rows others One; other 'echo "One.f: 3 changed functions, 2 that no property refuses: f 1 = 2 and not 1"'; say "changed functions that may survive" 0 "One.f${tab}failed${tab}.*${tab}expected: 2 of up to 2: it is free\$" rows others One
other 'echo "One.f: 300 changed functions, 3 that no property refuses: f 1 = 2 and not 1"'; say "more changed functions than may survive" 0 "One.f${tab}failed${tab}more than the 2 that its mark allows: 300 changed [^$tab]*\$" rows others One
other 'echo "g	it is a method of a class" > "$1/$2.left"; echo "One.f: 3 changed functions, 0 that no property refuses"; echo "One.g: NOT TRIED, it is a method of a class; 0 changed functions, none that no property refuses"'; say "a function that cannot be changed" 0 "One.g${tab}none${tab}NOT TRIED, it is a method of a class[^$tab]*\$" rows others One
props '-- no answer: g: it is a method'; say "a function that cannot be changed, with a reason" 0 "One.g${tab}none${tab}.*${tab}expected: it is a method\$" rows others One; props "-- free up to 2: f: it is free"
other 'echo "One.f: FAILED, a property refuses the program as it is: p_a: 2: No"'; say "a property that is false of the program at a small input" 0 "One.f${tab}failed${tab}FAILED, a property refuses the program as it is: p_a: 2: No\$" rows others One
other 'echo "One.f: FAILED, exit 124"'; say "a run that dies is not excused by the mark for survivors" 0 "One.f${tab}failed${tab}FAILED, exit 124\$" rows others One; other 'echo "ghc: out of memory (requested 1 bytes)"; exit 251'; say "nor is a run that reports nothing" 0 "One.f${tab}failed${tab}FAILED, others.sh ends with 251: ghc: out of memory (requested 1 bytes)\$" rows others One
late='echo "One.f: 3 changed functions, 0 that no property refuses, 1 without an answer in time"'; other "$late"; say "nor is a function without an answer" 0 "One.f${tab}none${tab}[^$tab]*\$" rows others One; props '-- no answer: f: it is slow'; say "a function without an answer has a separate mark" 0 "One.f${tab}none${tab}.*${tab}expected: it is slow\$" rows others One
other 'echo "One.f: 3 changed functions, 2 that no property refuses: f 1 = 2 and not 1"'; say "the mark for no answer does not excuse survivors" 0 "One.f${tab}failed${tab}[^$tab]*\$" rows others One; other 'echo "One.f: 3 changed functions, 1 that no property refuses, 2 without an answer in time: f 1 = 2 and not 1"'; say "the mark for no answer does not excuse both at once" 0 "One.f${tab}failed${tab}[^$tab]*\$" rows others One; props '-- free up to 1: f: it is free'; say "the mark for survivors does not excuse both at once" 0 "One.f${tab}failed${tab}[^$tab]*\$" rows others One
props '-- free up to 1: f: it is free
-- no answer: f: it is slow'; say "the two marks together excuse both" 0 "One.f${tab}failed${tab}.*${tab}expected: 1 of up to 1: it is free; it is slow\$" rows others One; props '-- | One.'; other 'echo "One.f: 3 changed functions, of 300 in time, 0 that no property refuses"'; say "only a few of the changed functions in time" 0 "One.f${tab}none${tab}[^$tab]*\$" rows others One
several='-- no answer up to 2: f: it is slow'; props "$several"; other "$late"; say "as many without an answer as a mark allows" 0 "One.f${tab}none${tab}.*${tab}expected: 1 of up to 2: it is slow\$" rows others One
other 'echo "One.f: 9 changed functions, 0 that no property refuses, 3 without an answer in time"'; say "more without an answer than the mark allows" 0 "One.f${tab}none${tab}[^$tab]*\$" rows others One
other 'echo "One.f: 2 changed functions, 0 that no property refuses, 2 without an answer in time"'; say "all changed functions without an answer" 0 "One.f${tab}none${tab}[^$tab]*\$" rows others One
other 'echo "One.f: 3 changed functions, 0 that no property refuses"'; say "a mark that is no longer needed" 0 '^note: One.f has an answer to each, and a mark: it is slow$' rows others One; props '-- | One.'
touch nothing; say "a module whose functions are not known" 1 'STOP: .*: others One$' rows others One; rm nothing

# the versions that are allowed; the compiler here returns the value of `f` in
# the program that it gets
mkdir -p "$p/allowed" "$k/ghc/_build/stage1/bin"; export GHC_TREE="$k/ghc"; script "$GHC_TREE/_build/stage1/bin/ghc" 'for x; do :; done; sed "s/.*f = //; s/[ ;].*//" "$x"'
free() { printf 'three\tf = 1\tf = %s\tany number will do\tf\n' "$1" > "$p/allowed/One.txt"; }; free 3; props '-- | One.'; program "$fine"; say "a version that is allowed" 0 "^allowed${tab}One.three${tab}passed${tab}3 properties accept it; allowed: any number will do\$" rows allowed One
free '1 + 0'; say "an allowed version that gives the same answer as the program" 0 "One.three${tab}failed${tab}it gives the same answer at its example[^$tab]*\$" rows allowed One; printf 'three\tg = 1\tf = 3\tso\tf\n' > "$p/allowed/One.txt"; say "an allowed version of a text that the program does not have" 0 "One.three${tab}failed${tab}no such place[^$tab]*\$" rows allowed One; free 3
two "passed, 5 tests" "FAILED, after 1 tests: No"; say "an allowed version that a property refuses" 0 "One.three${tab}failed${tab}TOO DETAILED: p_a refuses it[^$tab]*\$" rows allowed One; for w in 'idle, 1 tests met the premise' 'silent, every answer is Unknown' 'no answer, slow'; do two "passed, 5 tests" "$w"; say "an allowed version for which a property is ${w%%,*}" 0 "One.three${tab}none${tab}a property says nothing about it: One.p_a at Rough: ${w%%,*}[^$tab]*\$" rows allowed One; done
program 'exit 139'; say "an allowed version under which the tests die" 0 "One.three${tab}none${tab}the test program ends with 139[^$tab]*\$" rows allowed One; touch refuse; say "an allowed version that GHC refuses" 0 "One.three${tab}failed${tab}GHC refuses it\$" rows allowed One; rm refuse
echo "verdicts: done"; exit $bad
