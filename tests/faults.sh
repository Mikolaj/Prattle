#!/bin/sh
# usage: tests/faults.sh
#
# Plants faults in a small kit under MADE that has a check `good`, one that
# never passes, and a run `many` with two verdicts. It checks that the test
# program, TESTS, is red where it has to be, says why, and enters the right
# results.
kit=$(cd "$(dirname "$0")/.." && pwd); k=$MADE/toy; bad=0; rm -rf "$k"; mkdir -p "$k/kit/checked" "$k/kit/tests" "$k/ghc/_build/stage1/bin"; cd "$k/kit" || exit 2
export MADE="$k/made" GHC_TREE="$k/ghc"; unset MAKE SLOW; t=tests/1.2.3; tab=$(printf '\t'); cp "$kit/checked/on" checked/
script() { printf '#!/bin/sh\n%s\n' "$2" > "$1"; chmod +x "$1"; }
script "$GHC_TREE/_build/stage1/bin/ghc" 'echo 1.2.3'; script make.sh 'for s; do echo "== $s"; done; [ ! -f stop ]'; script good 'echo fine'
verdicts="printf 'many\tx\tpassed\nmany\ty\tfailed\tso\n'"; script many "$verdicts; echo the end"
printf 'good | fine | ./good\nbad | fine | echo rather bad\n' > checked/checks.list; echo 'many | ^the end$ | ./many "$@"' > tests/runs.list; : > checked/proofs.list; : > tests/faults.list; cp "$kit/tests/left-out.tsv" tests/; echo '# none' > tests/expected.tsv; printf 'smoke check.good\nfirst many\n' > tests/tiers.list
# A table counts in seconds, and if a pass and a failure have the same second it
# takes the failure. So there is a second between a failure and the pass after
# it, and between two failures if the words of the second one are needed.
verdict() { if [ "$1" = 0 ]; then echo "$2: as it should be"; else bad=1; echo "NOT AS IT SHOULD BE: $2"; tail -12 said; fi; }
# WHAT, 0 or 1, PATTERN, NAME.. ; the tests of these names have to end with this
# status and print this
run() {
  what=$1 want=$2 words=$3; shift 3; "$TESTS" "$@" > said 2>&1; code=$?; [ $code = "$want" ] && grep -q -- "$words" said; verdict $? "$what"; }
table() { grep -q -- "$3" "$t/$2.tsv"; verdict $? "$1"; } # WHAT KIND PATTERN

known() { printf '%s\t*\tnot yet\n' "$@" > tests/expected.tsv; }
known check.bad many.y; run "failures that are known beforehand, without a table" 0 '^many: 2 passed, 1 failed as expected, 0 failed' check many; "$TESTS" show check.bad | grep -q 'expected to, because not yet'; verdict $? "the reason of a known failure"
known many.x many.y; run "a known failure passes" 0 'x: passes, so its line in tests/expected.tsv can go: not yet' many; known many.y many.q; run "a known failure that its run does not report" 1 '1 without a verdict, as q: the run says nothing about it' many
known check.nobody; run "a known failure that no list has" 1 'expected.tsv has check.nobody, which no list has' many; echo '# none' > tests/expected.tsv; run "a mark is gone with its line" 1 'bad: fails, and is not' check; rm -r $t
script many "$verdicts; echo the end"; run "the first run with a version of GHC" 0 'its 1 failures are taken as expected' many; run "the second run with this version" 0 '^many: 2 passed, 1 failed as expected' many; table "the table has the reason" many "^y$tab-$tab\\*${tab}so\$"
script many "$verdicts; printf 'many\tw\tfailed\tno\n'; echo the end"; run "a failure that the first run did not have" 1 'w: fails, and is not expected to: no' many; rm -r $t
parts="printf 'many\tp.x\tpassed\nmany\tp.y\tfailed\tso\n'"; script many "$parts; echo the end"; run "the first run of a part of a kind" 0 'its 1 failures are taken as expected' many.p
script many "$parts; printf 'many\tp.w\tfailed\tno\n'; echo the end"; run "a new failure where the table has something of this program" 1 '^  p.w: fails, and is not expected to: no' many.p; table "this failure has no mark" many "^p.w$tab-$tab[^$tab]*$tab${tab}no\$"
script many "$parts; printf 'many\tp.w\tpassed\nmany\tq.x\tfailed\tno\nmany\tq.z\tpassed\n'; echo the end"; run "a new failure of a program that is not in the table" 0 'its 1 failures are taken as expected' many; rm -r $t
script many "printf 'many\tx\tpassed\nmany\ty\tfailed\tdifferent: at 3\n'; echo the end"; run "another value than in GHC in the first run" 1 'y: fails, and is not expected to: different' many; rm -r $t
echo 'other | ^the end$ | ./other "$@"' >> tests/runs.list; script other "printf 'other\tx\tfailed\tso\nother-part\tx\tfailed\tso\n'; echo the end"
run "a failure in the first run of a kind that has no line with first" 1 '^  x: fails, and is not expected to: so' other; run "the second time" 1 'other-part: 0 passed, 0 failed as expected, 1 failed' other; sed -i '/^other/d' tests/runs.list; rm -r $t
script many "$verdicts; printf 'many\tz\tfailed\tlate\texpected: a gap\n'; echo the end"; known many.y; run "a failure whose script expects it" 0 '^many: 2 passed, 2 failed as expected' many; run "the second time" 0 '^many: 2 passed, 2 failed as expected' many
script many "$verdicts; printf 'many\tz\tnone\tlate\n'; echo the end"; run "a failure that its script no longer expects" 1 'z: fails, and is not expected to: no answer: late' many; rm -r $t; echo '# none' > tests/expected.tsv; script many "$verdicts; echo the end"
run "an unexpected failure" 1 'bad: fails, and is not expected to: without the words' make check many
"$TESTS" expect 1.2.3 check many > said; run "no fault" 0 '^many: 2 passed, 1 failed as expected, 0 failed' make check many
table "a test that passed in a run of all" check "^good$tab\\*$tab-\$"; table "a failure with its words" many "^y$tab-$tab\\*${tab}so\$"
run "a tier" 0 '^smoke: [0-9]* s' smoke; ! grep -q bad said; verdict $? "the tier has the tests of its list"
script good true; run "a check that says nothing" 1 'good: lost, it passed at .*without the words fine' check; run "a lost test, the second time" 1 'good: lost' check
"$TESTS" expect 1.2.3 check > said; run "a lost test is not expected by the name of its kind" 1 'good: lost' check; "$TESTS" expect 1.2.3 check.good > said
echo 'more | fine | echo fine' >> checked/checks.list; run "a loss that is expected" 0 '^check: 1 passed, 2 failed as expected, 0 failed' check
script good 'echo fine'; sleep 1; run "a test that passes again" 0 'good: passes, and was expected to fail' check; table "the test no longer has a mark" check "^good$tab[^$tab]*$tab[^$tab]*$tab${tab}without the words"; script good 'echo "$MADE/x"; false'; run "the test is lost again" 1 'good: lost' check; table "the table does not have the folder of this machine" check "exit 1: MADE/x"
script good 'echo "NOT AS IT SHOULD BE: this"; echo fine; false'; run "a script that says in the middle what is wrong" 1 'good: lost' check; table "the table has that line and no other" check "${tab}exit 1: NOT AS IT SHOULD BE: this\$"
script good 'echo "noPool: NOT NOTICED, without the words"; echo "a hole in a proof: told"; echo fine; false'; sleep 1; run "a script that plants faults and reports that one was not noticed" 1 'good: lost' check; table "the table has the line of this fault" check "${tab}exit 1: noPool: NOT NOTICED, without the words\$"
script good 'echo "STOP: as planted"; echo "NOT NOTICED: no line with this"; echo fine; false'; sleep 1; run "an unnoticed fault after a STOP that the script expects" 1 'good: lost' check; table "the table has the line of this fault and not the STOP" check "${tab}exit 1: NOT NOTICED: no line with this\$"
script good 'echo fine; echo 3 wrong'; run "a check that finds something wrong" 1 'good: lost' check
# there was something to kill, and it did not end by itself
gone() { [ -f began ] && [ ! -f ended ] && ! ps ax | grep -q "[s]leep 60[.]$$\$"; verdict $? "$1"; rm -f began ended; }
script good "echo fine; touch began; timeout 100 sleep 60.$$; touch ended"; SLOW=0.002 run "a check that does not finish" 1 'it did not finish within 30 min times 0.002' check.good; gone "the check is killed with everything that it started"
"$TESTS" check.good > said 2>&1 & while [ ! -f began ] && kill -0 $!; do sleep 0.1; done; sleep 0.5; kill $!; wait $!; gone "the check is killed when the test program is stopped"
script good 'echo "fine; CONDITIONAL: on two claims"'; sleep 1; run "a pass under a condition" 0 'OK, under a condition' check.good; table "the table has the condition" check "^good$tab[^$tab]*$tab[^$tab]*${tab}on two claims$tab"
script good 'echo fine'; run "only an expected failure" 0 '^check: 0 passed, 1 failed as expected' check.bad
"$TESTS" show many.x many.y > before; script many "$verdicts; exit 1"; run "a run that dies" 1 '2 without a verdict, as x: the run did not finish, exit 1' many
"$TESTS" show many.x many.y | cmp -s - before; verdict $? "the tests of a run that dies keep their verdicts"; table "the run itself failed" many "^run$tab\\*$tab[^*]*$tab.*did not finish"
script many "printf 'many\tz\tpassed\n'; echo the end"; run "a test that the run does not report" 1 '2 without a verdict, as x: the run says nothing about it' many; table "a test that is new in the run" many "^z$tab"
script many "$verdicts; echo the end"; touch stop; run "make.sh stops" 1 '3 without a verdict, as good: make.sh: exit 1' check; rm stop
sed -i /more/d checked/checks.list; run "a test that is gone from its list" 1 '1 without a verdict, as more: not in checked/checks.list any more' check; sed -i "/^more/d" $t/check.tsv; run "a test that is gone from its list and from the table" 0 '^check: 1 passed' check; echo 'smoke check.goo' > tests/tiers.list; run "a test that no table and no run has" 1 "^no run has a test many.w" many.w; script many "$verdicts; printf 'many\tw\tpassed\n'; echo the end"; sleep 1; run "a test of a run that no table has yet" 0 "^many: 3 passed" many.w; echo > tests/tiers.list; run "a tier without tests" 1 "has nothing for smoke" smoke; echo "smoke check.goo" > tests/tiers.list; run "a tier with a test that is not there" 1 'no test check.goo;' smoke
script good '[ ! "$COUNT$SEED$HARNESS$KIT" ] && echo fine'; COUNT=1 SEED=3 HARNESS=x KIT=y run "numbers of tests, a seed, a harness and a kit from the shell" 0 '^COUNT=1 is ignored' check.good
script good 'echo fine'; for x in 2097152 none; do MEMORY=$x run "a MEMORY of $x" 1 "^MEMORY is $x, and AnTT does not begin with less than 3145728 KiB\$" check.good; done; MEMORY=3145728 run "the least MEMORY that is accepted" 0 '^check: 1 passed' check.good
less() { (ulimit -d 3145728; MEMORY=4194304 "$TESTS" "$@"); }; less check.good > said 2>&1; [ $? = 1 ] && grep -q '^this shell allows a process 3145728 KiB of memory, and MEMORY is 4194304$' said; verdict $? "a shell that allows less than MEMORY"
run "no such test" 1 'no test check.goo;' check.goo; echo 'worse | | echo' >> checked/checks.list; run "a check without words" 1 'not a line NAME' check; sed -i '$d' checked/checks.list
script good 'touch began; sleep 3; echo fine'; "$TESTS" check.good > first 2>&1 & while [ ! -f began ] && kill -0 $!; do sleep 0.1; done; run "two at once" 1 'another run of the tests' check; wait $!; verdict $? "the first of these two runs"
rm began; cp $t/check.tsv before; "$TESTS" check > first 2>&1 & while [ ! -f began ] && kill -0 $!; do sleep 0.1; done; kill -9 $!; cmp -s before $t/check.tsv; verdict $? "a run that is killed changes no table"
echo 'tree | fine | echo fine $MADE/trees/one/x' >> checked/checks.list; run "a check over a tree that make.sh did not finish" 1 '1 without a verdict, as tree: make.sh did not finish the tree one' check.tree
mkdir -p "$MADE/trees/one"; touch "$MADE/trees/one/finished"; run "and over a finished one" 0 '^check: 1 passed' check.tree; sed -i '$d' checked/checks.list; sed -i '/^tree/d' $t/check.tsv
script good false; sed -i "s/^good$tab[^$tab]*/good${tab}2099-01-01 00:00:00 abc1234/" $t/check.tsv; run "a pass of a later run does not hide a failure" 1 'good: lost, it passed at 2099' check.good
script good 'echo fine'; echo 'smoke make' > tests/tiers.list; MAKE=no run "a tier without make.sh" 0 '^make: 2 passed' smoke; echo "smoke check.goo" > tests/tiers.list; "$TESTS" record nowhere/1.2.3/check.tsv > said 2>&1; [ $? = 1 ]; verdict $? "a table that is not there"
touch stop; MAKE=no run "without make.sh, when a step is out of date" 1 '1 without a verdict, as good: make.sh: exit 1' check.good; rm stop
script many "printf 'many\tx\tpassed\nmany\tw\tpassed\nmany\tz\tpassed\nmany\ty\tfailed\tdifferent: at 3\n'; echo the end"; run "another value than in GHC, where a failure is expected" 1 '^  y: fails, and is not expected to: different: at 3' many
: > tests/runs.list; run "a run that is gone from its list" 1 'without a verdict, as run: not in tests/runs.list any more'
echo "faults of the tests: done"; exit $bad
