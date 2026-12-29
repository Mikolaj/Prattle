#!/bin/bash
# usage: rattle/prove.sh [PROGRAM..] ; checks whether Rattle's compiler still
# gives its verdict on each PROGRAM of programs.list, by default on all. The
# verdict is that each run of the executable that exits, or each call of the
# function that returns, does what GHC's Core of the Haskell prototype evaluates
# to.
#
# The last line for each program is its verdict, or `NO VERDICT, at STEP: ..`
# with the place. The exit status is 1 if a program has no verdict.
#
# Everything is made again each time, in WORK, by default MADE/rattle-work,
# which is emptied first: nothing that an earlier run left counts. The steps
# are:
#
#   made     the printer, the linker and the cuts, with which the kit's trees
#            are made, are the current ones: `make.sh same`
#   tree     the kit's tree is made from the current Haskell, handwritten
#            texts and trusted files; the verdict is about the copy that is
#            compared
#   library  Rattle's library is proved, by this compiler, from its current
#            text; compiler.sh proves it
#   logic    the compiler's AnTT accepts the tree, with all its proofs and no
#            assumption
#   interface, contracts, theorem, typing CRATE ; theorem program ;
#   verdict PROGRAM
#            the steps of the compiler
#   run      the executable, run once on the input of examples.list, gives the
#            output and the status in that list: no theorem says that the
#            memory is enough
#   promise  first, no text in make.sh, trusted/, checked/ or rattle/, or of
#            Rattle's library, was written during the run, so all steps have
#            read the same texts. Second, the texts that say what all this
#            means are those that were accepted in promises.record, by
#            texts.py. A promise that was made weaker can still be proved, and
#            so can one whose words mean less than before
#
# usage: rattle/prove.sh PROGRAM accept ; names each text that differs from the
# one in promises.record, or is not there, and records there that you have read
# them all.
#
# usage: rattle/prove.sh PROGRAM trial CRATE ; is for writing a proof. It prints
# the goals of the CRATE in its current state, over what the last run left of
# the kit's tree. The contracts of our crates below it are made again from their
# texts, whether these are proved or not. It gives no verdict.
#
# usage: rattle/prove.sh PROGRAM plain ; builds PROGRAM from the current
# state of its crates, in a few seconds and WITHOUT ANY PROOF, into
# WORK/PROGRAM.plain/PROGRAM, and runs it on the input of examples.list. It
# needs no tree. Nothing is proved about the result.
. "$(dirname "$0")/compiler.sh"; work=${WORK:-$MADE/rattle-work}; bad=0
row() { grep -v '^#' "$here/programs.list" | awk -v p="$1" 'p == "" {print $NF} p == $NF'; }
no() { echo "$p: NO VERDICT, at $at: $*"; exit 1; }
copy_crates() { local c; mkdir -p "$W/crates/program/src"; for c in $ours; do rm -rf "${W:?}/crates/${c:?}"; cp -r "$here/crates/$c" "$W/crates/" || no "there is no crate $c"; done
  cp "$here/crates/$p/main.rt" "$W/crates/program/src/"; if [ "$function" ]; then mkdir -p "$W/crates/program/proofs"; cp "$function" "$W/crates/program/proofs/Lib.antt"; return; fi
  cp -r "$here/shell/specs" "$here/shell/proofs" "$W/crates/program/"; echo "pub from Rattle.$p.specs use prototype" > "$W/crates/program/proofs/Own.antt"; }

# sets what the lists say about $p; a function has a separate proof of main.rt,
# crates/PROGRAM/main.antt, instead of shell/
lists() {
  at=programs.list; ours=$(row "$p"); [ "$ours" ] || no "it has no row there"; read -r tree ours <<< "$ours"; [ -f "$here/crates/$p/main.rt" ] || no "there is no rattle/crates/$p/main.rt, which says what is promised"
  read -r _ module names <<< "$(grep "^$tree " "$kit/checked/proofs.list")"; tested=$(sed -n 's/.*# .* tested //p' <<< "$names"); names=${names%%#*}; function=$here/crates/$p/main.antt; [ -f "$function" ] || function=; }
made() { at=made; same=$("$kit/make.sh" same tools plugin library primitives check 2>&1) || no "$(tail -1 <<< "$same"): run ./make.sh, which also makes the trees"; }

# TREE LINKED.json [accept] ; sets $odd to what texts.py reports, and $read to
# the mark of the texts. Before that it sets the words for the last line, which
# say on which conditions on GHC the kit's theorems rest: codes.py finds them in
# what is linked, and make.sh in the texts of GHC
texts() {
  local x; x=$(cd "$kit/checked" && ./on python3 -B -c 'import json, sys, codes; d = json.load(open(sys.argv[1])); print(*codes.marks(d, d["roots"]), sep="; ")' "$2") || no "codes.py ends with an error"; x="$x$(sed -n 's/^CONDITIONAL: //p' <<< "$same")"
  caveat=${tested:+ (one step tested, not proved: that $tested does what its first version did)}${x:+ (only $x)}; core="GHC's Core of ${names%% *} in $module.hs"
  odd=$(R=$R "$kit/checked/on" python3 -I -B "$here/texts.py" "$p" "$1" "$core, from $(sed -n 's/.* \(.*hs\)$/\1/p' "$1/from.program" | paste -sd' ' -), by GHC$(sed -n 's/.*, version / /p' "$MADE/revisions")$caveat" "$({ cat "$LIB/linux.hashes"; for c in $base cli; do for s in interface contracts theorem typing; do from $c $s; done; done; } | sha256sum | cut -c1-16)" $3) || no "texts.py ends with an error"; read=${odd%% *} odd=${odd#* }; }

# what the compiler refuses: the function that it names, or the goal whose
# answer has the error
refused() { # LOG STATUS
  local e f n; [ $2 = 1 ] && e=$(grep -m1 '^error' "$1" | cut -c1-300) && [ "$e" ] || no "the compiler ended with $2 and reported no error, so this says nothing about the program: $(tail -2 "$1" | cut -c1-300 | paste -sd' ' -)"
  no "$(grep -o -- '--> .*' "$1" | cut -d' ' -f2 | while IFS=: read -r f n _; do case $f in
    */proofs/*) echo "\`$(head -n "$n" "$f" | sed -n 's/^\(pub \)\{0,1\}\([^ -][^ ]*\) .*: .*/\2/p' | tail -1)\` in ${f#"$W/crates/"}";; esac; done | sort -u | paste -sd, - | sed 's/,/, /g; s/$/: /; s/^: //')$e; see $1"; }
by() { at="$1 $2"; [ "$1" != step ] || at="$2 $3"; [ "$1" != logic ] || at=logic; echo "== $p: $at"; "$@" > "$W/log" 2>&1 || refused "$W/log" $?; }

# copies the finished tree $tree to $W/tree and compares the copy with the
# current texts
tree() {
  local t=$MADE/trees/$tree new=$W/new d=$W/tree x f k; anew="./make.sh trees makes the tree again, or says what no longer holds"
  [ -f "$t/finished" ] || no "MADE has no finished tree $tree: ./make.sh trees makes it"
  mkdir -p "$d/src" "$new/antt/src" "$new/out"; cp "$t"/antt/src/*.antt "$d/src/"; ln -s . "$d/antt"; cp -r "$t/build" "$t"/from.* "$t/modules.sums" "$d/"
  file=$kit/checked/programs/$module.hs
  x=$("$kit/checked/from.sh" compare "$d/from.program" "$d" "$file" 2> /dev/null); [ -z "$x" ] || no "$x has changed since the tree was made; $anew"
  x=$("$kit/checked/from.sh" compare "$d/from.hands" "$d" "$kit/checked/proofs/$tree"); [ -z "$x" ] || no "$x is a handwritten file that has changed since the tree was made; $anew"
  for f in "$kit"/trusted/*.antt "$kit"/checked/tree/*.antt; do k=${f##*/}; [ $k = Mono.antt ] || cmp -s "$f" "$d/src/$k" || no "$k of the tree differs from ${f#"$kit/"}; $anew"; done
  x=$("$kit/checked/from.sh" compare "$d/modules.sums" "$d" modules); [ -z "$x" ] || no "the modules of the tree were changed: $x; $anew"
  # nothing shows whether the Core in the tree was changed, so it is printed and
  # linked once more
  "$kit/checked/project.sh" "$new"; [ ! -f "${file%.hs}.kinds" ] || cp "${file%.hs}.kinds" "$new/kinds"
  { FLAGS= "$kit/checked/core.sh" "$new" "$file" && "$kit/trusted/link.sh" --quiet --kit "$new" "$module" $names && "$kit/checked/on" python3 "$kit/checked/shapes.py" "$new"; } > "$new/out/log" 2>&1 || no "GHC, the linker or shapes.py refuses $module.hs: $(tail -2 "$new/out/log" | cut -c1-300)"
  for k in Program Mono Own; do f=$new/antt/src/$k.antt; [ ! -e "$f" ] && [ ! -e "$d/src/$k.antt" ] || cmp -s "$f" "$d/src/$k.antt" || no "$k.antt of the tree is not what is printed from $module.hs now; $anew"; done
  for x in $tested; do x=$("$kit/checked/tested.sh" "$x") || no "$x"; echo "   $x"; done
  # removes what prove.sh wrote there
  rm -f "${d:?}"/src/Said*.antt "${d:?}"/src/Case[!a-z]*.antt; ls "$d/src" | sed '/^Lib\.antt$/d; s/\(.*\)\.antt$/pub mod \1/' > "$d/Lib"; mv "$d/Lib" "$d/src/Lib.antt"; }

program() { # the verdict of $p, in a separate shell
  lists; at=begin W=$work/$p; mkdir -p "$work"; exec 8> "$W.lock"; flock -n 8 || no "another run is using $W: set another WORK for this one"
  [ $# = 0 ] || { [ -f "$W/logic.hashes" ] || no "$W is empty: first run it without trial"; copy_crates; at="trial of $2"; [[ " $ours program " = *" $2 "* ]] || no "its row of programs.list has no crate $2"
    for c in $ours; do [ "$c" != "$2" ] || break; for s in interface contracts; do by step $s "$c"; done; done; echo "a trial of $2, and no verdict:"; step trial "$2"; exit; }
  rm -rf "${W:?}"; mkdir -p "$W"; touch "$W/begun"
  echo "== $p: made"; made
  at=tree; echo "== $p: tree"; tree
  at=library; echo "== $p: library"; [ -x "$bin" ] || no "there is no compiler at $bin"; anew="rattle/compiler.sh library proves it, in about 40 minutes"
  [ "$(hashes "$stated")" = "$(cat "$LIB/logic.hashes")" ] && [ "$(hashes "$linux")" = "$(cat "$LIB/linux.hashes")" ] || no "the logic in $LIB is not that of $R; $anew"
  for c in $base cli; do for s in interface contracts theorem typing; do fresh $c $s || no "the $s of $c in $LIB is missing, or was not made by this compiler, called as compiler.sh calls it now, from the text in $R; $anew"; done; done
  copy_crates; at=promise; texts "$W/tree" "$W/new/build/linked.json"
  at=logic; hashes "$linux" tree > "$W/logic.hashes"; cp -RL "$LIB/linux" "$W/logic"; chmod -R u+w "$W/logic"
  by logic "$W/logic" "$linux" tree; for c in $ours; do for s in interface contracts theorem typing; do by step $s "$c"; done; done
  by step theorem program; by step verdict "$p"; [ ! -s "$W/log" ] || no "the compiler added a note to its verdict: $(head -3 "$W/log" | cut -c1-300 | paste -sd' ' -)"
  at=run; echo "== $p: run"; read -r _ status input output <<< "$(grep "^$p " "$here/examples.list")"; [ "$output" ] || no "it has no line in examples.list"
  printf "${input#-}" | "$kit/checked/on" -t 20 "$W/$p.proved" > "$W/example" 2> "$W/log"; x=$?; [ $x = "$status" ] && printf "${output#-}" | cmp -s - "$W/example" ||
    no "it is proved, but on the input of examples.list it ends with $x$([ $x -le 124 ] || echo ", so a signal ended it, as when the memory is not enough"), and not with the status $status and the output that are given there: see $W/example"
  at=promise; x=$(find -H "$kit"/{make.sh,trusted,checked,rattle} "$R"/{library,examples/zlib/cli} "$bin" "$LIB"/*.from -type f -cnewer "$W/begun" ! -path "*/__pycache__/*" | head -3 | paste -sd' ' -); [ -z "$x" ] || no "it is proved, but these files changed while this ran, so not all steps have read the same texts: $x: run it again"
  [ -z "$odd" ] || no "it is proved, but what the verdict says depends on texts that have not been accepted: $odd: read them, and then run rattle/prove.sh $p accept"
  if [ -z "$function" ]; then echo "$p: VERDICT: each run of $W/$p.proved that exits, and whose reads and writes succeed, does what $core evaluates to$caveat; texts $read"
  else echo "$p: VERDICT: each call of the function in rattle/crates/$p/main.rt that returns gives what $core evaluates to$caveat; texts $read; $W/$p.proved is one use of it"; fi; }

plain() { # nothing that this prints may be mistaken for a verdict
  lists; at=plain W=$work/$p.plain; rm -rf "${W:?}"; mkdir -p "$W"; copy_crates; local x d list=; [ -x "$bin" ] || no "there is no compiler at $bin"
  for c in $base cli $ours; do list="$list $c=$(ls "$(folder "$c")"/src/{lib,main}.rt 2> /dev/null)$(for d in $(direct "$c"); do printf ',%s' "$d"; done)"; done
  rattle build --crate-name program --unproved --library-crates "$(tr ' ' , <<< "$base")" --output "$W/$p" $list "program=$W/crates/program/src/main.rt$(for d in $(direct program); do printf ',%s' "$d"; done)" > "$W/log" 2>&1 || no "the compiler refuses it, even without proofs: $(grep -m1 '^error' "$W/log" | cut -c1-300); see $W/log"
  read -r _ status input output <<< "$(grep "^$p " "$here/examples.list")"; [ "$output" ] || { echo "$p: built WITHOUT ANY PROOF, and not run, since examples.list has no line for it: $W/$p"; exit; }
  printf "${input#-}" | "$kit/checked/on" -t 20 "$W/$p" > "$W/example" 2> "$W/log"; x=$?
  [ $x = "$status" ] && printf "${output#-}" | cmp -s - "$W/example" && x="as examples.list has it" || { bad=1; x="with the status $x and the output in $W/example, NOT as examples.list has it"; }
  echo "$p: built WITHOUT ANY PROOF: $W/$p; on the input of examples.list it ends $x"; exit $bad; }

if [ "$2" = plain ]; then p=$1; (plain); exit; fi
if [ "$2" = accept ]; then p=$1; lists; made; t=$MADE/trees/$tree; at=accept; [ -f "$LIB/cli.typing.from" ] || no "Rattle's library is not proved yet: rattle/compiler.sh library"; [ -z "$("$kit/checked/from.sh" compare "$t/from.program" "$t" "$kit/checked/programs/$module.hs" 2> /dev/null)" ] || no "the tree is not made from the current Haskell: run ./make.sh trees"; texts "$t" "$t/build/linked.json" accept; echo "$p: accepted, texts $read: ${odd:-nothing is new}" | sed 's/; /\n   /g'; exit; fi
if [ "$2" = trial ]; then p=$1; (program trial "$3"); exit; fi
for p in ${*:-$(row)}; do (program) || bad=1; done; exit $bad
