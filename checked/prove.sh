#!/bin/sh
# usage: checked/prove.sh [TREE...]
#
# Checks trees that make.sh made, by default all of proofs.list.
#
# It first checks that `make.sh check` has passed for the current cuts and rows,
# that make.sh finished the tree, and that the tree is about the right machine
# and Core:
#
# - the Haskell and the hand files are those that it was made from (from.sh),
# and nobody has written into its modules since;
# - its project file and its files of trusted/ and of tree/ are those of the
# kit, and the definitions of Rattle that project.sh copies for it are the
# current ones;
# - Program is what the linker writes now for the Core that GHC prints here once
# more, and Mono and Own are what shapes.py writes.
#
# All this is compared again after the kernels have run, since the scripts that
# prove.sh runs could write there.
#
# Then said.py states again the theorem of each NAME that proofs.list has
# for the tree, and says where it holds. A case, for which cases.py looks,
# shows that all premises of the theorem can hold at once. A handwritten
# theorem, after a `#` in proofs.list, has to be printed by AnTT as it is in
# statements.record, where a reader judges what its names stand for; it has a
# handwritten case, or the word `conditional`.
#
# AnTT checks the complete tree with an empty cache and refuses holes.
# assumed.py checks in AnTT's report whether any module of the tree, printed,
# handwritten or of the kit, assumes something. Then antt-core, the second and
# proved kernel of AnTT, checks what AnTT left in that cache, and has to know
# each theorem by its name. It is beside antt, or where ANTT_CORE says.
#
# Last, stands.py compares with definitions.record whether each theorem holds
# where it did, whether the tree is still counted separately for the same
# reasons, and whether what the names of the theorems stand for is unchanged;
# the beginning of stands.py says which names these are.
#
# For a tree of properties, whose module is in ../properties/, the names are
# those that properties/wanted.sh prints: no line `-- not proved: REASON` or
# `-- refuted` is above them. Each has to have a second theorem, in the module
# Proved: that the machine on its Core never returns a No. properties/stated.py
# states it again in the module Stated. If it requires the laws of an order too,
# stated.py adds to the case that the order there obeys them.
#
# At its end a line of proofs.list may have `tested NAME`: the program has a
# second version of the function NAME, since the kit does not support the first
# one. The theorems are about the second one, and tested.sh compares the two
# with GHC, here, each time. The tree fails if they differ.
#
# Some trees are counted separately and not among the proved ones, but they do
# not fail for that. Their last line says why, after `CONDITIONAL: `, with each
# reason if there are several:
#
# - cases.list says `NO CASE` for a theorem;
# - said.py says `NO SPEC` for a function, whose plain function nobody wrote;
# - a theorem is `conditional`;
# - the tree has a line with `tested NAME`;
# - a theorem about a property requires more than a value of each argument;
# - there is a condition on GHC, see `marks` in codes.py, for what is linked
# now; then said.py has to print it for a theorem too;
# - a handwritten type is not the one of the function.
#
# usage: checked/prove.sh accept TREE
#
# Writes the handwritten statement of TREE into statements.record, and the rest
# into definitions.record. Run it when you have read them.
#
# usage: checked/prove.sh accept kit
#
# Does the same for the texts of the kit that the statements depend on:
# all of trusted/, and those of tree/ that define a name in a statement.
# definitions.record has a line with a hash for each. prove.sh stops before
# the first tree if one of them is not the text that was read, even if only a
# comment is new.
kit=$(cd "$(dirname "$0")" && pwd); made=$(cd "${MADE:-$kit/../made}" && pwd); bin=${ANTT:-$kit/../antt-target/release/antt}; bad=0; case $bin in /*) ;; *) bin=$(cd "$kit/.." && pwd)/$bin; export ANTT=$bin;; esac  # a path that does not begin with a slash is relative to the top of the kit, as in make.sh
accept= proved=0 under= empty= asking= core_only= marked= second_version= d=
core=${ANTT_CORE:-$(dirname "$bin")/antt-core}; case $core in /*) ;; *) core=$(cd "$kit/.." && pwd)/$core;; esac
# SECONDS ARGUMENT..; a complete tree has to be done within the 30 minutes that
# the test program gives it
antt() { t_=$1; shift; "$kit/on" -t "$t_" "$bin" "$@"; }
[ "$1" != accept ] || { accept=accept; shift; [ $# = 1 ] || { echo "STOP: accept takes one TREE, whose statement you have read, or the word kit"; exit 2; }; }
old=$("$kit/../make.sh" same tools plugin library primitives check 2>&1) || { echo "STOP: what the trees are linked with is out of date: $(echo "$old" | tail -1)"; exit 1; }
# A script that judges. Python imports no module from its folder except
# names.py, none from the user's packages, and no compiled file that somebody
# has left, since there is no folder under /dev/null.
judge() { s_=$1; shift; "$kit/on" python3 -I -B -X pycache_prefix=/dev/null "$kit/$s_" "$@"; }
hash() { cat "$@" 2> /dev/null | sha256sum | cut -d' ' -f1; }
# SCRIPT, its output, a pattern for the last line ; a script that ends early,
# without an error, has judged nothing
ended() {
  case $(printf '%s\n' "$2" | tail -1) in $3) ;; *) echo "  ${d:+$d: }$1 ended early"; return 1;; esac; }
! grep -q '^kit ' "$kit/proofs.list" || { echo "STOP: a tree cannot have the name kit, which stands for the texts of the kit in definitions.record"; exit 1; }
if [ "$accept$*" = acceptkit ]; then judge stands.py kit accept; exit; fi
read_=$(judge stands.py kit) && ended stands.py "$read_" '  * texts of the kit, as definitions.record has them' || {
  x=$(echo "$read_" | sed -n 's/^  [A-Z]*: text //p' | paste -sd' ' -); [ "$x" ] || { echo "$read_"; echo "STOP: stands.py did not report whether the texts of the kit are the accepted ones"; exit 1; }
  echo "STOP: the statements depend on texts of the kit that differ from the accepted ones: $x"; echo "Check what has changed there, even if it is only a comment, and whether each statement still says what it should; then run checked/prove.sh accept kit"; exit 1; }
# WHOSE FILE.. ; the tree has to have these files; their hashes are recorded
# here, before a script that makes trees runs
has() {
  whose=$1; shift; for f in "$@"; do has="$has$(hash "$f") ${f##*/} $whose
"; done; }
# compares the files of the tree $d with those recorded by `has`, and with
# what they are made from; runs a second time after everything that could have
# written there
compared() {
  while read -r x f whose; do [ ! "$f" ] || [ "$(hash "$src/$f")" = "$x" ] || { echo "  $d: $f differs from $whose$again"; ok=0; }; done <<EOF
$has
EOF
  x=$("$kit/from.sh" compare "$t/from.program" "$t" "$file"); [ -z "$x" ] || { echo "  $d: it is not made from the current program: $x; run rm $t/finished and make.sh trees$again"; ok=0; }
  x=$("$kit/from.sh" compare "$t/from.hands" "$t" $texts); [ -z "$x" ] || { echo "  $d: it is not made from the current handwritten files: $x; run make.sh trees$again"; ok=0; }
  ! sed 's/--.*//' "$src"/*.antt | grep -qw Rattle || { diff -r "${RATTLE_TREE:-$kit/../../rattle}/rattle/examples/zlib/format/specs" "$made/zlib/src/format/specs" && cmp "$kit/zlib/types.antt" "$made/zlib/src/format/types.antt"; } > /dev/null 2>&1 || { echo "  $d: Rattle's definitions in MADE/zlib are out of date; run make.sh trees$again"; ok=0; }
  x=$("$kit/from.sh" compare "$t/modules.sums" "$t" modules); [ -z "$x" ] || { echo "  $d: its modules are not those that make.sh left there: $x; to keep what was changed there, move it into the handwritten files, see take.sh, and run make.sh trees; to drop it, run rm $t/finished and make.sh trees$again"; ok=0; }
  [ "$(hash "$t/antt/antt-project.json")" = "$project" ] || { echo "  $d: antt-project.json differs from what project.sh writes$again"; ok=0; }
  x=$(find -L "$src" -mindepth 1 -type d | head -1); [ -z "$x" ] || { echo "  $d: there is a folder among its modules, whose files are not compared: $x$again"; ok=0; }
  x=$(hash "$t/from.program" "$t/from.hands" "$t/modules.sums"); [ -z "$again" ] || [ "$x" = "$lists" ] || { echo "  $d: the lists of what it is made from have changed$again"; ok=0; }
  lists=$x again="; this was not so when prove.sh began: a script that it runs has written there"; }
# a character that can occur in a name of AnTT
word='[^][:space:]"$`*?\;&|<>(){}=.[]'
for d in ${*:-$(grep -v '^#' "$kit/proofs.list" | cut -d' ' -f1)}; do
  t=$made/trees/$d; src=$t/antt/src; ok=1; new=$made/tmp/prove.$d; [ -f "$t/finished" ] || { echo "$d: make.sh did not finish this tree: run ./make.sh trees"; bad=1; continue; }
  read -r _ m names <<EOF
$(grep "^$d " "$kit/proofs.list")
EOF
  # if there were two marks, only the text after the last one would be checked
  case $names in *'#'*'#'*) echo "$d: after the # in proofs.list there must be one MODULE.THEOREM and one MODULE.CASE; the line has a second #"; bad=1; continue;; esac
  tested=$(echo "$names" | sed -n 's/^[^#]*#\(.* \)tested \(.*\)$/\2/p'); [ ! "$tested" ] || names=$(echo "$names" | sed 's/ tested .*//; s/ *#$//')
  read -r by_hand case_ <<EOF
$(echo "$names" | sed -n 's/# *$/# ?/; s/.*# *//p')
EOF
  # without a case cases.py stops
  case "$by_hand|$case_" in *' '*) form=;; '|' | *.*'|' | *.*'|conditional' | *.*'|'*.*) form=1;; *) form=;; esac
  [ $form ] || { echo "$d: after the # in proofs.list there must be MODULE.THEOREM and then MODULE.CASE or the word conditional; these can be followed by: tested NAME"; bad=1; continue; }
  names=${names%%#*}; conditional=; [ "$case_" != conditional ] || conditional="; CONDITIONAL: only under the claims before each arrow of $by_hand, which are not proved here"
  same_=; for n in $tested; do x=$("$kit/tested.sh" "$n") && same_="$same_ $n" || ok=0; echo "  $d: $x"; done
  hands=$kit/proofs/$d texts=$kit/proofs/$d file=$kit/programs/$m.hs props=
  case $m in ../properties/*) p=${m##*/}; props=1 hands=$t/hands file=$kit/properties/$p.hs names=$("$kit/properties/wanted.sh" "$p") texts=$("$kit/properties/texts.sh" "$p");; esac
  has= again=; for f in "$kit"/../trusted/*.antt "$kit"/tree/*.antt; do [ "${f##*/}" = Mono.antt ] || has "that of the kit" "$f"; done
  # Prints the Core again from the Haskell, since nothing guarantees that the
  # one in the tree is unchanged, and links it. Then shapes.py writes Mono and
  # Own from the linker's files.
  rm -rf "$new"; mkdir -p "$new/out" "$new/antt/src"; cp "$kit/tree/Mono.antt" "$new/antt/src/"; "$kit/project.sh" "$new"; project=$(hash "$new/antt/antt-project.json")
  from=$file; [ ! "$props" ] || from=$("$kit/properties/source.sh" "$new" "$p"); [ ! -f "${from%.hs}.kinds" ] || cp "${from%.hs}.kinds" "$new/kinds"
  { FLAGS= "$kit/core.sh" "$new" "$from" && "$kit/../trusted/link.sh" --quiet --kit "$new" "$(basename "$m")" $names; } > "$new/out/link" 2>&1 || { echo "  $d: the linker:"; tail -3 "$new/out/link"; ok=0; }
  has "what the linker writes now" "$new/antt/src/Program.antt"; linked=$(hash "$new/build/linked.json")
  [ ! -f "$new/build/linked.json" ] || "$kit/on" python3 "$kit/shapes.py" "$new" > "$new/out/shapes" 2>&1 || { echo "  $d: shapes.py:"; tail -3 "$new/out/shapes"; ok=0; }
  has "what shapes.py writes now" "$new/antt/src/Own.antt"
  if [ -f "$new/antt/src/Own.antt" ]; then own=own; has "what shapes.py writes now" "$new/antt/src/Mono.antt"; else own=; has "that of the kit" "$kit/tree/Mono.antt"; fi
  [ "$(hash "$new/build/linked.json")" = "$linked" ] || { echo "  $d: linked.json differs from what the linker wrote: shapes.py, or something that it imports, has written there"; ok=0; }
  compared
  marks=; [ ! -f "$new/build/linked.json" ] || marks=$(cd "$kit" && ./on python3 -c 'import json, sys, codes; d = json.load(open(sys.argv[1])); print(*codes.marks(d, d["roots"]), sep="\n")' "$new/build/linked.json") || ok=0; rm -rf "$new"
  if [ "$by_hand" ]; then
    (cd "$t/antt" && antt 120 type --no-cache "src/${by_hand%%.*}.antt" "${by_hand#*.}" 2> /dev/null) > "$t/out/said.txt"; said=$(tr -s ' \n' ' ' < "$t/out/said.txt")
    [ "${said% }" ] || { echo "  $d: AnTT prints no statement for $by_hand"; ok=0; accept=; }
    if [ $accept ]; then { grep -v "^$d " "$kit/statements.record"; echo "$d $by_hand $said"; } > "$t/out/record"; cp "$t/out/record" "$kit/statements.record"; fi
    grep -qxF -- "$d $by_hand $said" "$kit/statements.record" && echo "  $by_hand: as statements.record has it: $said" || {
      if cut -d' ' -f1,2 "$kit/statements.record" | grep -qxF -- "$d $by_hand"; then echo "  $d: $by_hand does not say the same as in statements.record: $said"
      else echo "  $d: $by_hand has no line in statements.record yet: read what it says, and run checked/prove.sh accept $d: $said"; fi; ok=0; }
    [ "$conditional" ] || {
      (cd "$t/antt" && antt 120 type --no-cache "src/${case_%%.*}.antt" "${case_#*.}" 2> /dev/null) > "$t/out/case.txt"
      x=$(judge cases.py "$src" "$by_hand" "$case_" "$t/out/case.txt") && ended cases.py "$x" "  $by_hand: $case_ has all its premises met: *" || ok=0; echo "$x"; }
  fi
  none= asks= nospec= stated=; [ "$conditional" ] || {
    stated=$("$kit/on" python3 "$kit/said.py" ${props:+--properties} "$t" "$hands" $names) || ok=0; echo "$stated"
    [ ! "$props" ] || { proved_=$("$kit/on" python3 "$kit/properties/stated.py" "$t" $names) || ok=0; [ ! "$proved_" ] || echo "$proved_"; stated="$stated
$proved_"; }
    none=$(echo $(echo "$stated" | sed -n 's/^  \([^ ]*\): NO CASE: .*/\1/p'))
    asks=$(echo "$stated" | sed -n 's/^  \([^ ]*\): CONDITIONAL: /\1 /p' | sed ':a;N;$!ba;s/\n/; /g')
    nospec=$(echo "$stated" | sed -n 's/^  [^ ]*: NO SPEC for \(.*\): the plain function is made .*/\1/p' | sed 's/, /\n/g' | LC_ALL=C sort -u | sed ':a;N;$!ba;s/\n/, /g'); }
  [ ! "$marks" ] || [ "$conditional" ] || while read -r x; do echo "$stated" | grep -q -F "$x" || { echo "  $d: its theorems hold only $x, and said.py reports this for none of them"; ok=0; }; done <<EOF
$marks
EOF
  # empty, so that no old result is used or judged
  second=$t/second; rm -rf "$second"; mkdir "$second"
  (cd "$t/antt" && ANTT_CACHE_DIR="$second" antt 1200 report -j 1 src > "$t/out/report.json" 2> "$t/out/report.err"); code=$?
  # otherwise the file differs each time, and everything that depends on it runs
  # again
  sed -i 's/"seconds": *[0-9.]*/"seconds": 0/' "$t/out/report.json"
  [ "$conditional" ] || { x=$(echo "$stated" | judge cases.py each "$src" $names) && ended cases.py "$x" '  * theorems of said.py, each with a case or NO CASE' || { echo "$x"; ok=0; }; }
  rests=$(judge assumed.py "$t/out/report.json" "$src") && ended assumed.py "$rests" '* declaration(s) admitted, 0 not, in * modules; nothing assumed' && [ $ok = 1 ] || [ $code != 0 ] || code=1
  kernels=; if [ $code = 0 ]; then
    show=$({ for f in "$src"/Said*.antt; do [ ! -f "$f" ] || echo "$(basename "$f" .antt).$(sed -n 's/^pub \(.*-said\) :.*/\1/p' "$f")"; done; [ ! "$by_hand" ] || echo "$by_hand"; [ ! "$props" ] || for n in $names; do echo "Stated.$n-stated"; done; judge stands.py also "$d"; } | grep . | LC_ALL=C sort -u)
    # these names are arguments of antt-core, and some are from files that
    # said.py wrote
    odd=$(printf '%s\n' "$show" | grep -vx "$word$word*[.]$word$word*" | head -3)
    if [ "$odd" ]; then echo "  $d: this is not the name of a theorem: $odd"; code=1
    elif [ ! -x "$core" ]; then echo "  $d: SECOND KERNEL: there is no antt-core at $core"; code=1
    elif "$kit/on" -t 240 "$core" -j 1 --arena-nodes 16000000 --stack-size 256MiB --allow-native-ext nat --kernel proved --hashes $(printf '%s\n' "$show" | sed 's/^/--show Deep./') "$second" > "$t/out/second.txt" 2>&1; then
      kernels="; both kernels"; rm -rf "$second"; { echo "$stated"; [ ! "$marks" ] || echo "  Program: CONDITIONAL: $(echo "$marks" | paste -sd';' - | sed 's/;/; /g')"; } > "$t/out/stated.txt"
      x=$(grep '^kernel: ' "$t/out/second.txt" | sort -u | paste -sd' ' -); [ "$x" = 'kernel: proved' ] || { echo "  $d: SECOND KERNEL: not the proved one: ${x:-it does not say which it is}"; ok=0; }
      compared; [ $ok = 1 ] || code=1
      if [ $code = 0 ]; then x=$(judge stands.py "$d" "$t/out/second.txt" $own $accept < "$t/out/stated.txt") && ended stands.py "$x" "  $d: * theorems and * definitions that they mention, *definitions.record*" || code=1; echo "$x"; fi
    else echo "  $d: SECOND KERNEL: antt-core ends with $?, see out/second.txt: $(grep -v '^ *$' "$t/out/second.txt" | tail -1 | cut -c1-200)"; code=1; fi
  fi
  echo "$rests" | sed -n 's/^ASSUMED/  &/p'; echo "$d: exit $code; $(echo "$rests" | tail -1)$kernels$conditional${same_:+; CONDITIONAL: one step is tested and not proved: that$same_ does what its first version did}${none:+; CONDITIONAL: NO CASE for $none, so it is not shown that the premises of its theorem can hold at once}${asks:+; CONDITIONAL: $asks}${nospec:+; CONDITIONAL: NO SPEC for $nospec, whose plain function is made from the Core, so that a fault of the program is on both sides of the theorem}${marks:+; CONDITIONAL: $(echo $(echo "$marks" | sed '$!s/$/, and/'))}"
  if [ $code != 0 ]; then bad=1; "$kit/check.sh" "$t" all > "$t/out/all.txt" 2>&1; grep ': [A-Z][A-Za-z]*:' "$t/out/all.txt" | cut -c1-300 | head -3
  elif [ "$conditional$tested$none$asks$nospec$marks" ]; then
    [ ! "$tested" ] || second_version="$second_version $d"
    [ ! "$conditional" ] || under="$under $d"; [ ! "$none" ] || empty="$empty $d"; [ ! "$asks" ] || asking="$asking $d"; [ ! "$nospec" ] || core_only="$core_only $d"; [ ! "$marks" ] || marked="$marked$(echo "$marks" | sed "s/$/|$d/")
"
  else proved=$((proved + 1)); fi
done
old=$("$kit/../make.sh" same tools plugin library primitives check 2>&1) || { echo "STOP: what the trees are linked with was changed while prove.sh was running, so no tree counts: $(echo "$old" | tail -1)"; exit 1; }
[ "$proved$under$second_version$empty$asking$core_only$marked" != 0 ] || [ $bad = 1 ] || { echo "STOP: no tree"; bad=1; }
echo "$proved proved${empty:+; NO CASE for a theorem of each of:$empty}${under:+; conditional, not proved:$under}${second_version:+; one step tested, not proved:$second_version}${asking:+; a theorem under a condition in each of:$asking}${core_only:+; NO SPEC for a function of each of:$core_only}$(echo "$marked" | awk -F'|' 'NF == 2 {if (!($1 in t)) order[++n] = $1; t[$1] = t[$1] " " $2} END {for (i = 1; i <= n; i++) printf "; %s:%s", order[i], t[order[i]]}')"
exit $bad
