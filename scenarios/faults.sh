#!/bin/sh
# usage: scenarios/faults.sh ; plants faults, one at a time, in a small program
# under MADE that has a wish, two properties and two wrong versions. It checks
# that each kind of scenarios.sh is red where it has to be and says why: for a
# wrong example, for a version that is refused by another property than its own,
# and for a property that is always true.
kit=$(cd "$(dirname "$0")/.." && pwd); MADE=${MADE:-$kit/made}; mkdir -p "$MADE"; k=$(cd "$MADE" && pwd)/scenarios.faults; bad=0; rm -rf "$k"; mkdir -p "$k"; cd "$k" || exit 2
export MADE SCENARIOS="$k/toy" SCENARIOS_OUT="$k/out" CASES=300 BUDGET=20 COUNT=200 SEEDS=72; tab=$(printf '\t')
toy() { # the program, its texts and lists as they are without a fault
  rm -rf toy; mkdir -p toy/Toy/plain; echo '# none' > toy/free.list
  printf 'Module Toy, function double :: Integer -> Integer\n\nI want the double of a number.\n\nExamples:\n\n    double 3\n    =\n    6\n\n    double (-2)\n    =\n    -4\n' > toy/Toy/wish.txt
  printf 'module Toy (double) where\n\ndouble :: Integer -> Integer\ndouble n = n + n\n' > toy/Toy/Toy.hs; sed 's/n + n/2 * n/' toy/Toy/Toy.hs > toy/Toy/plain/Toy.hs
  printf 'module ToyProps where\n\nimport Say\nimport Toy (double)\n\np_twice :: Integer -> Say\np_twice n = is (double n == 2 * n)\n\np_even :: Integer -> Say\np_even n = is (even (double n))\n' > toy/Toy/ToyProps.hs
  printf '[{"module": "Toy", "point": "four", "edits": [["n + n", "4 * n"]], "says": "four times", "refused_by": "p_twice"},\n {"module": "Toy", "point": "odd", "base": "plain", "edits": [["2 * n", "2 * n + 1"]], "says": "one more", "refused_by": "p_even"}]\n' > toy/wrong.json; }
# WHAT, 0 or 1, PATTERN, KIND.. ; the run of this kind has to end with this
# status and print this
say() {
  what=$1 want=$2 words=$3; shift 3; "$kit/scenarios/scenarios.sh" "$@" > said 2>&1; code=$?
  if [ $code = "$want" ] && grep -q -- "$words" said; then echo "$what: as it should be"; else bad=1; echo "NOT AS IT SHOULD BE: $what"; cut -c1-600 said | tail -6; fi; }
fine() { if grep -q "$tab\(failed\|none\)$tab" said; then bad=1; echo "NOT AS IT SHOULD BE: $1 without a fault"; cut -c1-600 said; else echo "$1 without a fault: nothing is red"; fi; }

toy; say "the examples" 0 '^2 rows of examples$' examples; fine examples; say "the properties" 0 '^2 rows of scenario-property$' property; fine property
say "the wrong versions" 0 '^2 rows of scenario-wrong$' wrong; fine wrong; say "other answers and other functions" 0 '^3 rows of own$' own; fine own
sed -i 's/^    -4$/    4/' toy/Toy/wish.txt; say "a wrong example" 0 "^examples${tab}Toy.example2${tab}failed${tab}double (-2) is 4 in the wish, and the program returns -4\$" examples
sed -i 's/^    4$/    four/' toy/Toy/wish.txt; say "one that GHC refuses" 0 "Toy.example1${tab}failed${tab}GHC refuses it" examples; toy
sed -i 's/"p_twice"/"p_even"/' toy/wrong.json; say "a version that is refused by another property than the expected one" 0 "Toy.four${tab}failed${tab}refused by p_twice and not by p_even: four times\$" wrong; toy
sed -i 's/== 2 \* n/== 2 * n || n \/= 0/' toy/Toy/ToyProps.hs; say "a version that nothing refuses" 0 "Toy.four${tab}failed${tab}PASSES ALL: four times\$" wrong
sed -i 's/"refused_by": "p_twice"/"passes": "a free choice"/' toy/wrong.json; say "a wrong version that may pass" 0 "Toy.four${tab}failed${tab}PASSES ALL: four times${tab}expected: a free choice\$" wrong
sed -i 's/"n + n"/"n - n"/' toy/wrong.json; say "a version whose text to replace is not there" 0 "Toy.four${tab}failed${tab}no such place in the program" wrong; toy
sed -i 's/even (double n)/double n == double n/' toy/Toy/ToyProps.hs; say "a property that is always true" 0 "^own${tab}Toy.p_even${tab}failed${tab}CANNOT FAIL HERE: refuses 0%" own
sed -i 's/double n == double n/double 3 == double 3/' toy/Toy/ToyProps.hs; say "a property that was tested at a single input" 0 "Toy.p_even${tab}none${tab}too few to say" own; toy
sed -i 's/== 2 \* n/== 2 * n || n < 0/' toy/Toy/ToyProps.hs; say "another function that has all the properties" 0 "Toy.double${tab}failed${tab}.* give another function with all the properties: .*argument 1 without its sign: it differs at [^$tab]*\$" own
grep '^second' out/own/Toy/said | cut -f3 | sed 's/.*/Toy.double | & | the sign is free/' >> toy/free.list; say "other functions that the customer allows" 0 "Toy.double${tab}failed${tab}.*${tab}expected: the sign is free" own
sed -i '$d' toy/free.list; say "all of these except one" 0 "Toy.double${tab}failed${tab}[^$tab]*\$" own; toy
sed -i 's/== 2 \* n/== 3 * n/' toy/Toy/ToyProps.hs; say "a property that is false" 0 "Toy.p_twice${tab}failed${tab}seed 72: FAILED, after" property; say "a false property refuses the program" 0 "Toy.p_twice${tab}failed${tab}it refuses the program itself at " own; toy
echo x >> toy/wrong.json; say "a part that dies" 1 '^STOP: these runs did not finish, so no verdict counts: Toy$' wrong; say "no such program" 1 '^STOP: .*: Tony$' examples Tony
rm -f out/*/Toy/Toy out/*/Toy/ToyProps  # the next run begins without them
echo "faults of the scenarios: done"; exit $bad
