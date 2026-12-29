#!/bin/sh
# usage: tests/once.sh ; checks that the test program, TESTS, runs a command
# again if something that the command read has changed, and leaves it out if
# nothing has. This is done in a small kit under MADE, with a check for each way
# to read something.
#
# It cannot run under strace, since no process can be traced twice. So its line
# in tests/faults.list says ONCE=no, and it always runs.
kit=$(cd "$(dirname "$0")/.." && pwd); k=$(realpath "$MADE")/once; bad=0; rm -rf "$k"; mkdir -p "$k/kit/checked/programs" "$k/kit/tests" "$k/ghc/_build/stage1/bin" "$k/bin" "$k/away"; cd "$k/kit" || exit 2
export MADE="$k/made" GHC_TREE="$k/ghc" PATH="$k/bin:$PATH"; unset MAKE SLOW SEED; t=tests/1.2.3; cp "$kit/checked/on" checked/
script() { printf '#!/bin/sh\n%s\n' "$2" > "$1"; chmod +x "$1"; }
verdict() { if [ "$1" = 0 ]; then echo "$2: as it should be"; else bad=1; echo "NOT AS IT SHOULD BE: $2"; tail -12 said; cat "$MADE/passed/ran"; fi; }
script "$GHC_TREE/_build/stage1/bin/ghc" 'echo 1.2.3'; script make.sh 'mkdir -p "$MADE/library"; [ -f "$MADE/library/One" ] || echo one > "$MADE/library/One"; for s; do echo "== $s"; done'
for f in tests/left-out.tsv; do cp "$kit/$f" tests/; done; : > tests/codes.list; : > tests/steps.list; : > tests/refusals.list; : > tests/holes.tsv; : > tests/faults.list; : > tests/runs.list; : > tests/each.list; : > tests/goes.list; echo '# none' > tests/expected.tsv; echo 'smoke check' > tests/tiers.list; : > checked/proofs.list
# a check for each thing that can change, and one that reads nothing
echo 'one = 1' > checked/programs/One.hs; echo '#define ONE 1' > checked/programs/one.h; echo 'a b' > checked/some.list; echo tree > "$GHC_TREE/base"; script checked/tool 'cat "$1"'; script "$k/bin/antt" 'echo antt'
cat > checked/checks.list <<'EOF'
nothing | fine | echo fine
program | one | checked/tool checked/programs/One.hs
included | ONE | cat checked/programs/one.h
listed | a b | while read -r l; do echo "$l"; done < checked/some.list
variable | fine | echo "fine ${LATER:-} $ANTT"
library | one | cat $MADE/library/One
compiler | tree | cat $GHC_TREE/base
found | antt | antt
absent | none | if [ -f checked/programs/One.kinds ]; then echo kinds; else echo none; fi
folder | One.hs | ls checked/programs
mine | fine | d=$MADE/work/mine; mkdir -p $d; if [ -f $d/kept ]; then cat $d/kept > /dev/null; else echo kept > $d/kept; fi; echo fine
left | made | d=$MADE/work/left; rm -rf $d; mkdir -p $d; cat checked/programs/One.hs > $d/of; echo made
reads | one | cat $MADE/work/left/of
EOF
all='absent compiler folder found included left library listed mine nothing program reads variable'
# WHAT, the checks that have to run, STATUS, what the output has to contain,
# WORD.. for the test program
runs() {
  what=$1 want=$2 status=$3 words=$4; shift 4; "$TESTS" "${@:-check}" > said 2>&1; code=$?; got=$(cut -f1 "$MADE/passed/ran" 2> /dev/null | sed 's/^check\.//' | sort | paste -sd' ' -)
  [ "$got" = "$want" ] && [ $code = "$status" ] && grep -q -- "$words" said; verdict $? "$what ($got)"; }
fresh() { rm -f $t/check.tsv; }  # without the tests of another list
# the same tests as before, which make new records
again() { "$TESTS" check > said 2>&1; }
# Without a working strace every command runs. Where strace does not work, as on
# GitHub, nothing more can be tested.
without() {
  printf 'nothing | fine | echo fine\n' > checked/checks.list; fresh; again; all=nothing; mkdir "$k/none"; script "$k/none/strace" 'exit 1'
  PATH="$k/none:$PATH" runs "without a strace that works" "$all" 0 '^strace is missing'; again; }
strace -f -o /dev/null true 2> /dev/null || {
  without; echo "CONDITIONAL: if commands are skipped correctly, which was not tested, since strace does not work here"; echo "once: done"; exit $bad; }
# the order of `left` and `reads` is not fixed
mkdir -p "$MADE/work/left"; cp checked/programs/One.hs "$MADE/work/left/of"; runs "the first run" "$all" 0 '^check: 13 passed'
"$TESTS" check > said 2>&1; cp $t/check.tsv first; runs "the second run" '' 0 '^13 commands were left out'; tail -n +2 $t/check.tsv | cmp -s - "$k/kit/first.rest" 2> /dev/null; tail -n +2 first > a; tail -n +2 $t/check.tsv > b; cmp -s a b; verdict $? "the table of the second run has the same lines, except for the first"
grep -q 'a later run, which skipped what had not changed, had the same results: ' $t/check.tsv; verdict $? "the first line says when the commands were left out"
# one change at a time
echo '-- more' >> checked/programs/One.hs; runs "a program, and a command that reads what another one makes from it" 'left program' 1 '^check.reads has no verdict: it was left out, and since then .*/left/of has changed; the same command'
runs "the next run runs that command" reads 0 '^12 commands were left out'; runs "the run after that" '' 0 '^13 commands'
echo '#define TWO 2' >> checked/programs/one.h; runs "a file that is included" included 0 passed; echo 'c d' >> checked/some.list; runs "a list" listed 0 passed; echo '# more' >> checked/tool; runs "a script" program 0 passed
echo more >> "$MADE/library/One"; runs "the library" library 0 passed; echo more >> "$GHC_TREE/base"; runs "the tree of GHC" compiler 0 passed; echo '# more' >> "$k/bin/antt"; runs "a program that the shell finds" found 0 passed
mkdir "$k/first"; script "$k/first/antt" 'echo another antt'; PATH="$k/first:$PATH" runs "another program of this name, earlier in PATH" found 0 passed; again; runs "the program of before is found again" '' 0 passed
cp checked/on on.keep; echo '# more' >> checked/on; runs "the script that every command goes through" "$all" 0 passed; cp on.keep checked/on; again
SEED=3 runs "a variable that no test gets" '' 0 '^SEED=3 is ignored'; SLOW=2 runs "a variable that every script may use" "$all" 0 passed; again; LATER=now runs "a variable that is unknown here" "$all" 0 passed; again; ANTT=x runs "the name of AnTT" "$all" 0 passed; again
CPUS=0 runs "the CPUs" '' 0 passed; GNOME_X=3 LANE=9 runs "the desktop and the queue" '' 0 passed
echo x > checked/programs/One.kinds; runs "a file that was not there, which is one more in its folder" 'absent folder' 1 'absent: lost'; rm checked/programs/One.kinds; again; mkdir checked/programs/deep; runs "a new folder there" folder 0 passed; rmdir checked/programs/deep; again
touch checked/programs/One.hs; cp checked/programs/One.hs x; rm checked/programs/One.hs; mv x checked/programs/One.hs; runs "a file with the same text, and another time and place on the disk" '' 0 passed; chmod -x checked/tool; runs "a script that may not be run any more" program 1 'program: lost'; chmod +x checked/tool; again
# another command, or another pattern for its output
sed -i 's/^nothing .*/nothing | fine | echo "fine again"/' checked/checks.list; runs "other words of a command" nothing 0 passed; sed -i 's/^nothing .*/nothing | again | echo "fine again"/' checked/checks.list; runs "another pattern that its output has too" '' 0 passed
sed -i 's/^nothing .*/nothing | wrong | echo "fine again"/' checked/checks.list; runs "a pattern that its output does not have" nothing 1 'nothing: lost, .*without the words wrong'; runs "a failure, the second time" nothing 1 'nothing: lost'; sed -i 's/^nothing .*/nothing | fine | echo "fine again"/' checked/checks.list; sleep 1; runs "the first pattern again" nothing 0 passed
cp $t/check.tsv keep; sed -i "s/^nothing	[^	]*	[^	]*/nothing	2030-01-01 00:00:00 a	2099-01-01 00:00:00 b/" $t/check.tsv; runs "a test that failed since, by the table of another machine" nothing 0 passed; cp keep $t/check.tsv; again
runs "all commands, requested by the word again" "$all" 0 '^0 commands were left out' again check
# what a command leaves for itself, and for another command
echo other > "$MADE/work/mine/kept"; runs "a file that a command keeps for itself, and another one has changed" mine 0 passed; again; rm "$MADE/work/mine/kept"; runs "the same file deleted, not by a command of the kit" mine 0 passed; again
echo other > "$MADE/work/left/of"; again; again; runs "a file that one command makes for another, once both have run again" '' 0 passed; head -1 "$MADE/work/left/of" | grep -q '^one = 1$'; verdict $? "that file has its old text again"
# a command that is stopped, one that does not terminate, and a file that
# changes while a command runs
sed -i 's/^nothing .*/nothing | fine | cat checked\/some.list; touch began; sleep 2; echo fine/' checked/checks.list; rm -f began; "$TESTS" check.nothing > said 2>&1 & while [ ! -f began ] && kill -0 $!; do sleep 0.1; done; kill $!; wait $!; rm -f began; runs "a command that was stopped" nothing 0 passed
"$TESTS" again check.nothing > said 2>&1 & sleep 1.5; kill $!; wait $!; runs "one that was stopped while its record still stood" nothing 0 passed
rm -f began; echo e >> checked/some.list; "$TESTS" check > said 2>&1 & while [ ! -f began ] && kill -0 $!; do sleep 0.1; done; echo f >> checked/some.list; wait $!; grep -q 'check.nothing.*NO RECORD: it is not known what it has read: .*some.list' "$MADE/passed/ran"; verdict $? "a file that changed while the command ran"; "$TESTS" check > said 2>&1; grep -q '^check.nothing' "$MADE/passed/ran"; verdict $? "that command runs again"; runs "after that nothing runs" '' 0 passed
sed -i 's/^nothing .*/nothing | fine | echo fine; sleep 3/' checked/checks.list; SLOW=0.0005 "$TESTS" check.nothing > said 2>&1; [ $? = 1 ]; verdict $? "a command that is out of time"; runs "the command that was out of time runs again" nothing 0 passed check.nothing; sed -i 's/^nothing .*/nothing | fine | echo fine/' checked/checks.list; again
# a MADE that is restored into a fresh copy of the kit, as on GitHub: the times
# are different, and a program that make.sh puts there is missing
mv "$k/kit" "$k/old"; cp -r "$k/old" "$k/kit"; cd "$k/kit" || exit 2; runs "a fresh copy of the kit" '' 0 passed; mv checked/programs/one.h ..; runs "the copy without one of its files" 'folder included' 1 'included: lost'; mv ../one.h checked/programs/; sleep 1; again
rm "$MADE/said/check.nothing"; runs "what a command said is lost" nothing 0 passed
# a run that gives many verdicts, with a failure that is expected first and
# later is not
script many "cat checked/some.list; printf 'many\tx\tpassed\nmany\ty\tpassed\n'; echo the end"; echo 'many | ^the end$ | ./many "$@"' > tests/runs.list; "$TESTS" many > said 2>&1; "$TESTS" many > said 2>&1; grep -q '^1 commands were left out' said && grep -q '^many: 3 passed' said; verdict $? "a run with many verdicts"
# a failure at a time limit: it is expected, or it is not expected, or it is not
# the expected one
timed() { script many "cat checked/some.list; printf 'many\tx\t$1\n'; echo the end"; "$TESTS" many > said 2>&1; }
rm -f $t/many.tsv; timed 'none\tno input gave a value in time\texpected: none gives one'; runs "a failure at a limit that its script expects" '' 0 '^many: 1 passed, 1 failed as expected' many
timed 'failed\tno end within 3 s'; runs "an unexpected failure at a limit" many.run 1 '^  x: ' many; printf 'many.x\t*\tit is so in this test\tno end within\n' > tests/expected.tsv; "$TESTS" many > said 2>&1; runs "a marked failure at a limit" '' 0 ', 1 failed as expected' many
timed 'failed\tout of time'; runs "a marked failure that now has another reason" many.run 1 '^  x: ' many; echo '# none' > tests/expected.tsv; timed 'passed'; rm -f $t/many.tsv
# the order within a run: a command is left out, and one that runs later changes
# what it had read
printf 'early | . | cat checked/some.list\nlate | fine | sleep 1; cat checked/late.list; echo g >> checked/some.list; echo fine\n' > checked/checks.list; fresh; echo x > checked/late.list; again; again
echo y > checked/late.list; CPUS=${CPUS%%,*} runs "what was left out, where another command then changes a file that it had read" late 1 '^check.early has no verdict: it was left out, and since then .*some.list has changed; the same command will now run it'
echo '# nothing' > checked/late.list; grep '^early	' $t/check.tsv | grep -q '	-$'; verdict $? "what was left out keeps its line in the table"
# two commands that write the same file, first with different texts, then with
# the same text
printf 'here | fine | mkdir -p $MADE/work/two; echo here > $MADE/work/two/f; echo fine\nthere | fine | mkdir -p $MADE/work/two; echo there > $MADE/work/two/f; echo fine\n' > checked/checks.list; fresh; "$TESTS" check > said 2>&1; "$TESTS" check > said 2>&1
[ "$(grep -c '' "$MADE/passed/ran")" -ge 1 ]; verdict $? "of two commands that write one file, and not the same, one runs again"
sed -i 's/echo there >/echo here >/' checked/checks.list; again; again; runs "two commands that write one file with the same text" '' 0 passed
# a failure that is expected is known beforehand; a failure of another kind is
# not
printf 'red | fine | cat checked/some.list; false\n' > checked/checks.list; fresh; echo 'check.red | * | it is so in this test | exit 1' > tests/expected.tsv; sed -i 's/ | /\t/g' tests/expected.tsv; again; runs "a failure that is expected" '' 0 '^check: 0 passed, 1 failed as expected'
echo '# none' > tests/expected.tsv; runs "a failure that is no longer expected" red 1 'red: '; printf 'check.red\t*\tit is so in this test\tanother reason\n' > tests/expected.tsv; runs "a failure that is expected for another reason" red 1 'red: '; echo '# none' > tests/expected.tsv
# what is deleted once it has passed: not what another command has read, nor
# what was left by a command that did not pass
printf 'big | fine | d=$MADE/work/goes; mkdir -p $d/a $d/b; cat checked/some.list > $d/a/big; echo small > $d/a/small; echo x > $d/b/bad; echo fine\nsmall | small | cat $MADE/work/goes/a/small\nbad | fine | echo y > $MADE/work/goes/b/worse; false\n' > checked/checks.list; fresh
echo 'work/goes/*/*' > tests/goes.list; again; again; [ ! -e "$MADE/work/goes/a/big" ] && [ -e "$MADE/work/goes/a/small" ] && [ ! -e "$MADE/work/goes/b/bad" ] && [ -e "$MADE/work/goes/b/worse" ]; verdict $? "what is deleted and what stays"
cat "$MADE/passed/stays" > said; grep -q 'small	check.small has used it' said && grep -q 'worse	check.bad did not pass' said; verdict $? "the reasons why files stay"
runs "no command runs because of a deleted file" bad 1 '^2 commands were left out'
sed -i '/^bad/d' checked/checks.list; echo 'late | a b | cat $MADE/work/goes/a/big' >> checked/checks.list; sed -i '/^bad	/d' $t/check.tsv; runs "a new command that looks for a deleted file" late 1 'late: .*'
"$TESTS" check.big > said 2>&1; grep -q '^check.big' "$MADE/passed/ran"; verdict $? "the command that had written this file runs again"; runs "the new command finds the file" late 0 '^check: 3 passed'; runs "the file stays after that" '' 0 '^3 commands were left out'
echo 'late | none | if [ -f $MADE/work/goes/b/bad ]; then echo there; else echo none; fi' > checked/late; sed -i '/^late/d' checked/checks.list; cat checked/late >> checked/checks.list; rm checked/late; runs "a command that passes only without the deleted file" late 1 '^check.late has no verdict: it looked for .*bad, which was deleted once check.big had passed; that test runs again whenever it is requested'
"$TESTS" check.big > said 2>&1; runs "this command fails when the file is there" late 1 'late: .*without the words none'; : > tests/goes.list; sed -i '/^late	/d' $t/check.tsv
# what the command itself has made or removed, and what something else then puts
# there
cat > checked/checks.list <<'EOF'
own | ^0 | d=$MADE/work/own; mkdir -p $d; ls $d | wc -l
skip | fine | d=$MADE/work/skip; mkdir -p $d; if [ -f $d/no ]; then echo skipped; else echo fine; fi; echo x > $d/yes
lock | fine | k=$MADE/work/lk; if [ -f $k ]; then echo busy; else echo fine; fi; echo 1 > $k; rm $k
rights | none | for f in checked/programs/*; do if [ -x $f ]; then echo $f; fi; done; echo none
kinds | deep | ls checked/programs; ls checked/programs/deep; echo deep
earlier | fine | echo x > $MADE/work/earlier; echo fine
anew | ^0 | d=$MADE/work/anew; ls $d | wc -l; rm -rf $d; mkdir $d
dots | . | cat checked/programs/../dotted
EOF
fresh; mkdir -p checked/programs/deep "$MADE/work/anew"; ln -sfn some.list checked/dotted; "$TESTS" check > said 2>&1; runs "eight commands, the second time" '' 0 '^check: 8 passed'
touch "$MADE/work/anew/one"; runs "something in a folder that the command has listed, removed and made again" anew 1 'anew: lost'; again; ln -sfn late.list checked/dotted; runs "a link that is reached through a .. and now points to another file" dots 0 passed; rm checked/dotted; sed -i '/^dots /d' checked/checks.list; fresh; again
touch "$MADE/work/own/one"; runs "something in a folder that the command has made and listed, right after the run that made it" own 1 'own: lost'; rm "$MADE/work/own/one"; again
touch "$MADE/work/skip/no"; runs "a file that the command has looked for in a folder that it has made" skip 1 'skip: lost'; rm "$MADE/work/skip/no"; again; echo 2 > "$MADE/work/lk"; runs "a file that the command had looked for, written and removed" lock 1 'lock: lost'; again
chmod +x checked/programs/one.h; runs "a file that may be run now, in a folder that the command has listed" rights 0 passed; chmod -x checked/programs/one.h; again
rmdir checked/programs/deep; echo > checked/programs/deep; runs "a file instead of a folder of this name" 'kinds rights' 0 passed; rm checked/programs/deep; mkdir checked/programs/deep; again
sed -i 's@^earlier .*@earlier | fine | if [ -f $MADE/work/earlier ]; then echo bad; else echo fine; fi@' checked/checks.list; rm "$MADE/work/earlier"; runs "a file that an earlier form of the command had left, and that is gone" earlier 0 passed; echo > "$MADE/work/earlier"; runs "that file is there again" earlier 1 'earlier: lost'; rmdir checked/programs/deep
# a file that is accessed as a folder, directly and through a path below it; a
# folder that was there before, in which the command writes; and characters that
# are not ASCII
cat > checked/checks.list <<'E2'
globbed | fine | cat checked/some.list checked/*/*.h checked/some.list/ > /dev/null 2>&1; echo fine
turned | fine | if cd checked/turn 2> /dev/null; then echo a folder; else cat checked/turn; echo fine; fi
below | fine | d=$MADE/work/below; rm -rf $d; mkdir -p $d; echo x > $d/f; if [ -f $d/f/g ]; then echo there; else echo fine; fi
inside | fine | d=$MADE/work/inside; mkdir -p $d/old; ls $d; rm -f $d/f $d/old/f; echo x > $d/f; echo x > $d/old/f; echo fine
signs | fine | echo "a ∷ é \\u8759; \\n" > $MADE/work/signs; echo fine
E2
fresh; echo x > checked/turn; again; "$TESTS" again check > said 2>&1; runs "a file where a folder was expected, a folder in which the command writes, and signs" '' 0 '^check: 5 passed'
rm checked/turn; mkdir checked/turn; runs "a folder instead of that file" 'globbed turned' 1 'turned: lost'; rmdir checked/turn; echo x > checked/turn; sleep 1; again
sed -i '/^signs/s/∷/∶/' checked/checks.list; runs "another one of these signs" signs 0 passed; rm checked/turn; echo > "$MADE/work/below/f"; runs "a file with another text, which was opened as a folder" 'below globbed turned' 0 passed
# something that changes while the command runs and is not a text
under() { # WHAT, a command: it is run once the check has begun, which then has no record
  "$TESTS" again check > said 2>&1 & while [ ! -f "$k/began" ] && kill -0 $!; do sleep 0.1; done; sh -c "$2"; wait $!; rm "$k/began"; grep -q 'NO RECORD: it is not known what it has read: ' "$MADE/passed/ran"; verdict $? "$1"; }
export BEGAN="$k/began"; ln -sfn programs/one.h checked/turned; printf 'link | ONE | cat checked/turned; touch $BEGAN; sleep 2\n' > checked/checks.list; fresh; again; rm -f "$k/began"; under "a link that points to another file for a while" 'ln -sfn some.list checked/turned; ln -sfn programs/one.h checked/turned'
printf 'names | fine | mkdir -p checked/some; ls checked/some; echo x > checked/some/mine; touch $BEGAN; sleep 2; echo fine\n' > checked/checks.list; fresh; mkdir checked/some; again; rm -f "$k/began"; under "a name that is added to a folder in which the command writes too" 'echo > checked/some/theirs'; again; rm -f "$k/began"; under "a folder that is added there" 'mkdir checked/some/deep'
printf 'inside | fine | d=$MADE/work/inside; ls $d; rm -f $d/f $d/old/f; echo x > $d/f; echo x > $d/old/f; touch $BEGAN; sleep 2; echo fine\n' > checked/checks.list; fresh; again; rm -f "$k/began"; under "a new folder beside the one in which the command writes" 'mkdir "$MADE/work/inside/new"'
printf 'inside | fine | cat checked/some.list/x 2> /dev/null; cd checked/some.list 2> /dev/null; touch $BEGAN; sleep 2; echo fine\n' > checked/checks.list; fresh; cp checked/some.list keep; again; rm -f "$k/began"; under "a folder instead of a file that was opened as a folder" 'rm checked/some.list; mkdir checked/some.list'; rmdir checked/some.list; cp keep checked/some.list
rm -r checked/some checked/turned; unset BEGAN
# another copy of the kit over the same MADE
printf 'program | one | checked/tool checked/programs/One.hs\n' > checked/checks.list; fresh; again; runs "one kit" '' 0 passed; cp -r "$k/kit" "$k/two"; cd "$k/two" || exit 2; echo 'echo two' >> checked/tool; runs "another copy of the kit with the same MADE" program 0 passed; cd "$k/kit" || exit 2; runs "the first copy again" program 0 passed; rm -r "$k/two"
# only what the command has left is deleted
printf 'big | fine | mkdir -p $MADE/work/goes/c; for x in 1 2 3; do echo $x > $MADE/work/goes/c/$x; done; ls $MADE/work/goes/c; echo fine\n' > checked/checks.list; fresh; rm -rf "$MADE/work/goes"; again; echo by hand > "$MADE/work/goes/c/2"; echo 'work/goes/c/*' > tests/goes.list; "$TESTS" matrix.holes > said 2>&1
[ ! -e "$MADE/work/goes/c/1" ] && grep -q 'by hand' "$MADE/work/goes/c/2"; verdict $? "a file that was edited since then stays, while others are deleted"; : > tests/goes.list; rm -r "$MADE/work/goes"; again; echo 'work/goes/c/*' > tests/goes.list; "$TESTS" matrix.holes > said 2>&1; [ ! -e "$MADE/work/goes/c/2" ]; verdict $? "the edited file is deleted once the command has made it again"
runs "a command that has listed the folder from which its files went" '' 0 passed; : > tests/goes.list
without
echo "once: done"; exit $bad
