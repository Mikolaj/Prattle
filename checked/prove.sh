#!/bin/sh
# usage: checked/prove.sh [TREE...]
#        checked/prove.sh accept TREE
#
# Checks trees that make.sh put together, by default all of proofs.list.
#
# First it checks that make.sh finished the tree, and that the tree is about the
# right machine and Core: the Haskell and the handwritten files are those that
# it was made from (from.sh), its project file and its files of trusted/ and of
# tree/ are those of the kit, and Program, Mono and Own are what the linker and
# shapes.py write now.
#
# Then it checks for each NAME of proofs.list that the tree proves its theorem,
# which said.py states again and for which it reports where it holds. A case has
# to show that all premises of the theorem can hold at once.
#
# A handwritten theorem, after a `#` in proofs.list, has to be printed by AnTT
# as statements.record has it; what its names stand for is left to a reader. It
# needs a handwritten case, or the word `conditional`.
#
# A tree is counted separately, and does not fail for it, if cases.list has `NO
# CASE` for one of its theorems.
#
# AnTT checks everything in full, with an empty cache and without holes, and
# assumed.py checks in AnTT's report whether any module of the tree, printed,
# handwritten or from the kit, assumes something. Then antt-core, the second and
# proved kernel of AnTT, checks what AnTT left in that cache, and has to know
# each theorem by its name. antt-core is beside antt, or where ANTT_CORE says.
#
# For a tree of properties, whose module is in ../properties/, the names
# are those of the properties in the module that have no line `-- not
# proved: REASON` above them. Each needs a second theorem, in the module Proved:
# that the machine on its Core never reaches a No. properties/stated.py reads
# it. If the theorem also requires the laws of an order, stated.py adds to the
# case that the order there obeys them.
#
# `accept` writes the handwritten statement of TREE into statements.record. Use
# it after you have read it.
kit=$(cd "$(dirname "$0")" && pwd); made=$(cd "${MADE:-$kit/../made}" && pwd); bin=${ANTT:-$kit/../antt-target/release/antt}; bad=0; accept= proved=0 under= empty=
core=${ANTT_CORE:-$(dirname "$bin")/antt-core}
# SECONDS ARGUMENT..; a complete tree has to be done within the 30 minutes that
# the test program gives it
antt() { t_=$1; shift; "$kit/on" -t "$t_" "$bin" "$@"; }
[ "$1" != accept ] || { accept=1; shift; [ $# = 1 ] || { echo "STOP: accept takes one TREE, whose statement you have read"; exit 2; }; }
same() { [ ! -e "$1" ] && [ ! -e "$2" ] || cmp -s "$1" "$2" || { echo "  $d: $(basename "$2") is another one than $3"; ok=0; }; }
for d in ${*:-$(grep -v '^#' "$kit/proofs.list" | cut -d' ' -f1)}; do
  t=$made/trees/$d; src=$t/antt/src; ok=1; new=$made/tmp/prove.$d; [ -f "$t/finished" ] || { echo "$d: make.sh did not finish this tree: run ./make.sh trees"; bad=1; continue; }
  read -r _ m names <<EOF
$(grep "^$d " "$kit/proofs.list")
EOF
  read -r by_hand case_ <<EOF
$(echo "$names" | sed -n 's/# *$/# ?/; s/.*# *//p')
EOF
  # without a case cases.py stops
  case "$by_hand|$case_" in *' '*) form=;; '|' | *.*'|' | *.*'|conditional' | *.*'|'*.*) form=1;; *) form=;; esac
  [ $form ] || { echo "$d: behind the # in proofs.list has to stand MODULE.THEOREM and then MODULE.CASE, or the word conditional"; bad=1; continue; }
  names=${names%%#*}; conditional=; [ "$case_" != conditional ] || conditional="; CONDITIONAL: only under the claims before each arrow of $by_hand, which are not proved here"
  hands=$kit/proofs/$d texts=$kit/proofs/$d file=$kit/programs/$m.hs props=
  case $m in ../properties/*) p=${m##*/}; props=1 hands=$t/hands file=$kit/properties/$p.hs names=$("$kit/properties/wanted.sh" "$p") texts=$("$kit/properties/texts.sh" "$p");; esac
  for f in "$kit"/../trusted/*.antt "$kit"/tree/*.antt; do [ "${f##*/}" = Mono.antt ] || same "$f" "$src/${f##*/}" "that of the kit"; done
  rm -rf "$new"; mkdir -p "$new/out" "$new/antt/src"; cp "$kit/tree/Mono.antt" "$new/antt/src/"; cp -r "$t/build" "$new/"; rm -f "$new/build/linked.json"; [ ! -f "$t/kinds" ] || cp "$t/kinds" "$new/"; "$kit/project.sh" "$new"
  "$kit/../trusted/link.sh" --quiet --kit "$new" "$(basename "$m")" $names > "$new/out/link" 2>&1 && "$kit/on" python3 "$kit/shapes.py" "$new" >> "$new/out/link" 2>&1 || { echo "  $d: the linker:"; tail -3 "$new/out/link"; ok=0; }
  same "$new/antt/antt-project.json" "$t/antt/antt-project.json" "project.sh writes"
  "$kit/from.sh" "$t" "$file" | cmp -s - "$t/from.program" || { echo "  $d: it is not made from ${file#"$kit"/} as it is now: make.sh trees"; ok=0; }
  "$kit/from.sh" "$t" $texts | cmp -s - "$t/from.hands" || { echo "  $d: it is not made from the current handwritten files: make.sh trees"; ok=0; }
  for f in Program Mono Own; do same "$new/antt/src/$f.antt" "$src/$f.antt" "the linker and shapes.py write now"; done; rm -rf "$new"
  if [ "$by_hand" ]; then
    (cd "$t/antt" && antt 120 type --no-cache "src/${by_hand%%.*}.antt" "${by_hand#*.}" 2> /dev/null) > "$t/out/said.txt"; said=$(tr -s ' \n' ' ' < "$t/out/said.txt")
    [ "${said% }" ] || { echo "  $d: AnTT prints no statement for $by_hand"; ok=0; accept=; }
    if [ $accept ]; then { grep -v "^$d " "$kit/statements.record"; echo "$d $by_hand $said"; } > "$t/out/record"; cp "$t/out/record" "$kit/statements.record"; fi
    grep -qxF -- "$d $by_hand $said" "$kit/statements.record" && echo "  $by_hand: as statements.record has it: $said" || { echo "  $d: $by_hand does not say the same as in statements.record: $said"; ok=0; }
    [ "$conditional" ] || {
      (cd "$t/antt" && antt 120 type --no-cache "src/${case_%%.*}.antt" "${case_#*.}" 2> /dev/null) > "$t/out/case.txt"
      "$kit/on" python3 "$kit/cases.py" "$src" "$by_hand" "$case_" "$t/out/case.txt" || ok=0; }
  fi
  none=; [ "$conditional" ] || {
    stated=$("$kit/on" python3 "$kit/said.py" "$t" "$hands" $names) || ok=0; echo "$stated"
    [ ! "$props" ] || { proved_=$("$kit/on" python3 "$kit/properties/stated.py" "$t" $names) || ok=0; [ ! "$proved_" ] || echo "$proved_"; stated="$stated
$proved_"; }
    none=$(echo $(echo "$stated" | sed -n 's/^  \([^ ]*\): NO CASE: .*/\1/p')); }
  # empty, so that no old result is used or judged
  second=$t/second; rm -rf "$second"; mkdir "$second"
  (cd "$t/antt" && ANTT_CACHE_DIR="$second" antt 1200 report -j 1 src > "$t/out/report.json" 2> "$t/out/report.err"); code=$?
  rests=$("$kit/on" python3 "$kit/assumed.py" "$t/out/report.json" "$src") && [ $ok = 1 ] || [ $code != 0 ] || code=1
  kernels=; if [ $code = 0 ]; then
    show=$(for f in "$src"/Said*.antt; do [ ! -f "$f" ] || echo "--show Deep.$(basename "$f" .antt).$(sed -n 's/^pub \(.*-said\) :.*/\1/p' "$f")"; done; [ ! "$by_hand" ] || echo "--show Deep.$by_hand"
      [ ! "$props" ] || for n in $names; do echo "--show Deep.Proved.$n-cannot-fail"; done)
    if [ ! -x "$core" ]; then echo "  $d: SECOND KERNEL: there is no antt-core at $core"; code=1
    elif "$kit/on" -t 240 "$core" -j 1 --arena-nodes 16000000 --stack-size 256MiB --allow-native-ext nat --hashes $show "$second" > "$t/out/second.txt" 2>&1; then kernels="; both kernels"; rm -rf "$second"
    else echo "  $d: SECOND KERNEL: antt-core ends with $?, see out/second.txt: $(grep -v '^ *$' "$t/out/second.txt" | tail -1 | cut -c1-200)"; code=1; fi
  fi
  echo "$rests" | sed -n 's/^ASSUMED/  &/p'; echo "$d: exit $code; $(echo "$rests" | tail -1)$kernels$conditional${none:+; CONDITIONAL: NO CASE for $none, so it is not shown that the premises of its theorem can hold at once}"
  if [ $code != 0 ]; then bad=1; "$kit/check.sh" "$t" all > "$t/out/all.txt" 2>&1; grep ': [A-Z][A-Za-z]*:' "$t/out/all.txt" | cut -c1-300 | head -3
  elif [ "$conditional" ]; then under="$under $d"; elif [ "$none" ]; then empty="$empty $d"; else proved=$((proved + 1)); fi
done
[ "$proved$under$empty" != 0 ] || [ $bad = 1 ] || { echo "STOP: no tree"; bad=1; }
echo "$proved proved${empty:+; NO CASE for a theorem of each of:$empty}${under:+; conditional, not proved:$under}"
exit $bad
