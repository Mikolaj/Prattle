#!/bin/sh
# usage: tests/steps.sh ; runs make.sh, prove.sh and nofib.sh in a small kit
# under MADE, whose compilers, printers and AnTT are scripts of one line. It
# checks that a step runs again if something may be old, that it stops if
# something is missing, and that no tree is proved that make.sh did not finish.
#
# KIT is another kit to test.
kit=${KIT:-$(cd "$(dirname "$0")/.." && pwd)}; MADE=${MADE:-$kit/made}; mkdir -p "$MADE"; k=$(cd "$MADE" && pwd)/steps; bad=0; rm -rf "$k"; mkdir -p "$k/kit/checked/proofs/one" "$k/kit/trusted" "$k/ghc/_build/stage1/bin" "$k/rattle"; cd "$k/kit" || exit 2
export MADE="$k/made" GHC_TREE="$k/ghc" RATTLE_TREE="$k/rattle" ANTT="$k/antt" CPUS="${CPUS:-0}"; unset SLOW; t=$MADE/trees/one
script() { printf '#!/bin/sh\n%s\n' "$2" > "$1"; chmod +x "$1"; }
cp "$kit/make.sh" .; cp "$kit"/checked/on "$kit"/checked/check.sh "$kit"/checked/prove.sh "$kit"/checked/assumed.py checked/; echo 'a tree of GHC, ghc-1.2.3' > "$k/ghc/revision"; echo 'one' > "$k/rattle/revision"
script "$GHC_TREE/_build/stage1/bin/ghc" 'echo 1.2.3'; script checked/nofib.sh true; script checked/project.sh true
script checked/tool.sh '[ ! -f during ] || echo "// $$" >> checked/Tool.hs; mkdir -p "$1"; printf "#!/bin/sh\necho checked\n" > "$1/tool"; chmod +x "$1/tool"; [ ! -f stop ]'
script checked/start.sh '[ ! -f halt ] || kill -TERM 0; mkdir -p "$1/out" "$1/build" "$1/antt/src"; cp trusted/*.antt checked/tree/*.antt "$1/antt/src/"; echo "program z = lam" > "$1/antt/src/Program.antt"; [ ! -f refused ]'
mkdir checked/tree; echo machine > trusted/Machine.antt; echo mono > checked/tree/Mono.antt; : > checked/shapes.py; script trusted/link.sh 'echo "program z = lam" > "$3/antt/src/Program.antt"'
script checked/put.sh 'echo EqOne.antt > "$1/modules"; [ ! -f misfit ] && cp "$2/one.antt" "$1/antt/src/EqOne.antt"'
script "$ANTT" 'cat "'"$k"'/$1.said"'; echo 'one One f' > checked/proofs.list; echo 'a theorem' > checked/proofs/one/one.antt; touch checked/Tool.hs "$k/check.said"
report() { printf '{"verdict": "accepted", "trust": {"assumed": [%s], "native_extensions": ["nat"]}, "modules": [%s], "sums": {"admitted": 1, "not_admitted": 0, "modules": 1}}\n' "$1" "$2, $(module Machine), $(module Mono)" > "$k/report.said"; }
module() { printf '{"file": "%s/antt/src/%s.antt", "verdict": "accepted", "kernel_checked": true}' "$t" "$1"; }
# WHAT, 0 or 1, PATTERN, COMMAND.. ; the command has to end with this status and
# print this
say() {
  what=$1 want=$2 words=$3; shift 3; "$@" > said 2>&1 < /dev/null; code=$?
  if [ $code = "$want" ] && grep -q -- "$words" said; then echo "$what: as it should be"; else bad=1; echo "NOT AS IT SHOULD BE: $what"; grep -v '^cat: ' said | tail -6; fi; }

say "a step" 0 '^== tools$' ./make.sh tools; say "a step that is done" 0 'tools: as it was' ./make.sh tools; say "the step is up to date" 0 'tools: as it was' ./make.sh same tools
cp checked/Tool.hs before; echo x >> checked/Tool.hs; say "a change puts the step out of date" 1 'tools is out of date' ./make.sh same tools
touch stop; say "a step that stops" 1 'stopped at the step tools' ./make.sh tools; rm stop; cp before checked/Tool.hs; say "it runs again though all is as before it stopped" 0 '^== tools$' ./make.sh tools
echo x >> checked/Tool.hs; touch during; ./make.sh tools > said 2>&1; rm during; say "a text that changed while the step worked" 0 '^== tools$' ./make.sh tools
say "no such step" 2 'there is no step tres' ./make.sh tres
say "the check of the originals" 0 '^checked$' ./make.sh check; echo x >> checked/Tool.hs; say "the originals are checked again after a change of the tool" 0 '^checked$' ./make.sh tools check
mkdir -p "$k/ghc/_build/stage1/libraries/ghc-internal/build"; touch "$k/ghc/_build/stage1/libraries/ghc-internal/build/One.hi" "$k/ghc/_build/stage1/libraries/ghc-internal/build/Two.hi"
script trusted/print.sh 'mkdir -p "$1"; echo core > "$1/One.core"; kill -KILL $$'; say "a library that is only partly printed" 1 'STOP: print.sh did not finish' ./make.sh library
script trusted/print.sh 'mkdir -p "$1"; echo core > "$1/One.core"; echo "Two: no source"; exit 1'; say "a module that is not printed" 1 'STOP: these modules should be printed' ./make.sh library
script trusted/print.sh 'mkdir -p "$1"; for m in One Two; do echo core > "$1/$m.core"; done'; say "the whole library" 0 '^2 of 2 modules' ./make.sh library
say "a tree" 0 '^tree one: ' ./make.sh trees; echo 'another' > "$k/rattle/revision"; say "another Rattle" 0 '^tree one: ' ./make.sh trees
report '' "$(module Program), $(module EqOne)"; say "the proof of this theorem" 0 '^one: exit 0;' checked/prove.sh one
echo another > "$t/antt/src/Machine.antt"; say "another machine than that of the kit" 1 'Machine.antt differs from' checked/prove.sh one; cp trusted/Machine.antt "$t/antt/src/"
echo "program z = app" > "$t/antt/src/Program.antt"; say "a program that the linker does not write" 1 'Program.antt differs from' checked/prove.sh one; echo "program z = lam" > "$t/antt/src/Program.antt"
mkdir hands; echo x > hands/Program.antt; say "a module by hand with the name of the linker's" 1 'has the name of a file of the kit' "$kit/checked/put.sh" "$t" hands
mkdir -p "$k/again/antt/src"; echo old > "$k/again/antt/src/Program.antt"; : > Some.hs; say "a program that is not linked" 1 '' "$kit/checked/start.sh" "$k/again" Some.hs f; say "no old program is left" 1 '' cat "$k/again/antt/src/Program.antt"
report '' "$(module Program)"; say "a module that no other one names" 1 'EqOne.antt: not checked' checked/prove.sh one
report '"Deep.EqOne.f"' "$(module Program), $(module EqOne)"; say "an axiom" 1 'Deep.EqOne.f is assumed' checked/prove.sh one
: > "$k/report.said"; say "a report without a word" 1 'NO REPORT' checked/prove.sh one
report '' "$(module Program), $(module EqOne)"; echo 'one One f # EqOne.f conditional' > checked/proofs.list; say "a theorem under a condition" 0 'exit 0;.*; CONDITIONAL: only under' checked/prove.sh one
for w in misfit refused; do
  echo x >> checked/proofs/one/one.antt; say "the tree is made again" 0 '^tree one: ' ./make.sh trees; echo x >> checked/proofs/one/one.antt; touch $w; say "a tree with a $w" 1 'stopped at the step trees' ./make.sh trees
  say "this tree is not proved" 1 'did not finish this tree' checked/prove.sh one; say "this tree has no old theorems" 1 '' cat "$t/antt/src/EqOne.antt"; rm $w
done
printf 'one One f\ntwo Two f\n' > checked/proofs.list; mkdir checked/proofs/two; echo 'a theorem' > checked/proofs/two/one.antt; say "two trees" 0 '^tree two: ' ./make.sh trees
echo x >> checked/proofs/two/one.antt; touch halt; setsid -w ./make.sh trees > said 2>&1; rm halt; say "the tree that a stopped step did not reach" 1 'two: make.sh did not finish this tree' checked/prove.sh two
echo 'one One f # EqOne.f Conditional' > checked/proofs.list; say "the other tree is made again" 0 '^tree one: ' ./make.sh trees; say "a condition that is written in another way" 1 'there must be' checked/prove.sh one
echo 'one One f #' > checked/proofs.list; say "a mark with nothing after it" 1 'there must be' checked/prove.sh one
mkdir ci; script ci/run.sh 'echo DOWNLOADED'; cp "$kit/checked/nofib.sh" checked/; say "a tree of GHC without nofib" 1 "get it into this tree, as 'ci/run.sh'" checked/nofib.sh
echo "steps: done"; exit $bad
