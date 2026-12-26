#!/bin/sh
# usage: make.sh [STEP...]
#        make.sh accept LABEL...
#        make.sh also LABEL...
#        make.sh same [STEP...]
#
# Makes all generated files, from GHC's tree and the handwritten files, in MADE
# (by default made/, which git ignores). The steps are, in order: tools plugin
# library primitives check programs trees. Without a STEP all of them run. A
# step whose inputs have not changed is left out. `check` stops if the original
# of a cut or of a row has changed.
#
# `accept` writes the new hash of a cut (its name) or of a row (its scheme, in
# quotes), or of `all`. Use it after you have read the change. `also` does the
# same for a version of GHC that the kit supports beside the main one: the new
# hash is written beside the old one. `same` makes nothing, and ends with an
# error if one of these steps is out of date.
#
# Environment: GHC_TREE and RATTLE_TREE, by default ../ghc and ../rattle; ANTT,
# by default antt-target/release/antt, with antt-core beside it; and MADE.
kit=$(cd "$(dirname "$0")" && pwd); cd "$kit" || exit 2
export GHC_TREE=$(realpath "${GHC_TREE:-$kit/../ghc}") RATTLE_TREE=$(realpath "${RATTLE_TREE:-$kit/../rattle}") MADE="${MADE:-$kit/made}"; mkdir -p "$MADE/stamps"; MADE=$(cd "$MADE" && pwd)
g() { git --no-optional-locks -C "$1" "$2" $3 $4 $5; }
# NAME TREE ; a tree that checked/release.sh made has its revision in a file;
# git would answer for any repository that contains the tree
revision() {
  [ ! -f "$2/revision" ] || { echo "$1 $(tr '\n' ' ' < "$2/revision")"; return; }
  [ "$(g "$2" rev-parse --show-toplevel)" = "$2" ] || { echo "STOP: $2 is not a git tree and has no file 'revision'; for an installed release see checked/release.sh"; return 1; }
  echo "$1 $(g "$2" rev-parse HEAD) $(g "$2" describe --tags --always)"; [ -z "$(g "$2" diff HEAD --stat)" ] || echo "$1 has changes: $(g "$2" diff HEAD | cksum)"
}
# `same` does not change this file, since another run may be reading it
revisions=$MADE/revisions; [ "$1" != same ] || { revisions=$MADE/revisions.$$; trap 'rm -f "$revisions"' EXIT; }
[ "$1" = -1 ] || { revision GHC "$GHC_TREE" && "$GHC_TREE/_build/stage1/bin/ghc" --version && revision Rattle "$RATTLE_TREE"; } > "$revisions" 2>&1 || { cat "$revisions"; exit 1; }
lists() { grep -v '^#' "$1" | cut -d'#' -f1; }
# a second line for a tree, or a line that begins with a blank, would be
# ignored: here and in prove.sh, which calls this script first
[ "$1" = -1 ] || awk '/^#/ || !NF {next} !/^[^ \t]+ [^ \t]/ {print "STOP: this line of checked/proofs.list is not TREE MODULE NAME..: " $0; bad = 1} seen[$1]++ {print "STOP: checked/proofs.list has two lines for the tree " $1; bad = 1} END {exit bad}' checked/proofs.list || exit 1
blank=; [ "$1" = -1 ] || blank=$(find -L trusted checked -name '*[[:space:]]*' | head -3); [ ! "$blank" ] || { echo "STOP: a name with a blank in it, so changes of the file would be missed: $blank"; exit 1; }
# four programs of others, which are not in this repository
[ "$1" = -1 ] || checked/nofib.sh || exit 1
antt=${ANTT:-antt-target/release/antt}; [ -x "$antt" ] && [ -x "${ANTT_CORE:-$(dirname "$antt")/antt-core}" ] || { echo "STOP: AnTT is not at $antt with antt-core, its second kernel, beside it; set ANTT to its place, or build both with 'ci/run.sh fetch'"; exit 1; }

tools() { checked/tool.sh "$MADE/tools"; }
plugin() { checked/plugin.sh "$MADE/plugin"; }
library() {
  # hi: print.sh copies GHC's interface files if there are none
  L=$GHC_TREE/_build/stage1/libraries; rm -rf "$MADE"/library/* "$MADE/hi"
  # up to 9.12 a part of the library is in ghc-prim and ghc-bignum, and gets the
  # names of later versions here, as in trusted/PrintNames.hs; in later versions
  # these two have only a module Dummy
  of() { [ ! -d "$L/$1/build" ] || (cd "$L/$1/build" && find . -name '*.hi' ! -name Dummy.hi | sed "s@^\./$2@$3@; s@\.hi\$@@; s@/@.@g"); }
  { of ghc-internal; of ghc-prim GHC/ GHC/Internal/; of ghc-bignum GHC/Num/ GHC/Internal/Bignum/; of transformers; of containers/containers; } | LC_ALL=C sort > "$MADE/library.list"
  [ ! "$(uniq -d "$MADE/library.list")" ] || { echo "STOP: two modules of GHC's library would be printed under one name:"; uniq -d "$MADE/library.list" | head -5; return 1; }
  trusted/print.sh "$MADE/library" $(cat "$MADE/library.list") > "$MADE/library.out" 2>&1; code=$?
  # 1: some modules are not printed, see below
  [ $code -le 1 ] || { echo "STOP: print.sh did not finish, exit $code"; return 1; }
  echo "$(ls "$MADE"/library/*.core | wc -l) of $(wc -l < "$MADE/library.list") modules, $(cat "$MADE"/library/*.core | wc -l) definitions, $(cat "$MADE"/library/*.core | grep -c ' = refused ') refused"
  # two modules are never printed: the wrappers of primitive operations have no
  # source, and a flag of GHC's build decides which arithmetic of big numbers is
  # used
  cut -d' ' -f1,2 "$MADE/library.out" | sed 's/^/not printed: /'; ! cut -d' ' -f1,2 "$MADE/library.out" | grep -v '^GHC\.[A-Za-z.]*\(PrimopWrappers: no\|\.Backend\(\.Selected\)\{0,1\} failed:\)$' > "$MADE/library.left" ||
    { echo "STOP: these modules should be printed, and $MADE/library.out says why they are not:"; head -5 "$MADE/library.left"; return 1; }
  [ "$(ls "$MADE"/library/*.core)" ]
}
primitives() { checked/on "$MADE/tools/tool" primitives "$GHC_TREE" "$kit" "$MADE/primitives.core" && mkdir -p "$MADE/tests" && checked/on "$MADE/tools/tool" test "$GHC_TREE" "$kit" "$MADE/tests/Prims.hs" && echo "$(grep -vc ' = refused ' "$MADE/primitives.core") operations with a meaning, $(grep -c ' = refused ' "$MADE/primitives.core") stubs"; }
check() {
  for f in "$MADE"/library/*.core; do [ -f "${f%.core}.fields" ] || { echo "STOP: print.sh left no ${f%.core}.fields, so the fields of the constructors in this module would be compared with nothing"; return 1; }; done
  cat "$MADE"/library/*.fields | LC_ALL=C sort -u | cut -d' ' -f2- | LC_ALL=C sort | LC_ALL=C uniq -d > "$MADE/fields.out"
  [ ! -s "$MADE/fields.out" ] || { echo "STOP: print.sh gives these constructors other fields than GHC's build did:"; head -5 "$MADE/fields.out"; return 1; }
  [ "$(cat "$MADE"/library/*.fields | LC_ALL=C sort | LC_ALL=C uniq -d | head -1)" ] || { echo "STOP: no constructor has its fields from two modules, so nothing was compared"; return 1; }
  checked/on "$MADE/tools/tool" check "$GHC_TREE" "$kit" "$MADE/library" > "$MADE/check.out"; code=$?; cut -c1-2000 "$MADE/check.out"; return $code
}
programs() {
  lists checked/programs.list | while read -r d m names; do
    checked/core.sh "$MADE/programs/$d" "checked/programs/$m.hs" && trusted/link.sh "$MADE/programs/$d" "$m" $names > "$MADE/programs/$d/link.out" 2>&1; code=$?
    echo "$d: $(cut -c1-300 "$MADE/programs/$d/link.out" | head -3)"; [ $code = 0 ] || exit 1
  done
}
one_tree() { # NAME, on the CPU of this slot of xargs
  read -r d m names <<EOF
$(lists checked/proofs.list | grep "^$1 ")
EOF
  # what an earlier run made is deleted first, so that a tree that cannot be
  # made again has no old theorems. What was written there by hand is deleted
  # too: the tree is made only from the handwritten texts of the kit
  t=$MADE/trees/$d; checked/from.sh keep "$t" || return 1; rm -f "$t"/antt/src/*.antt
  case $m in ../properties/*)
    checked/properties/tree.sh "$t" "${m#../properties/}" > "$MADE/trees.$d.out" 2>&1 || { echo "$d:"; grep -A9 '^STOP\|: exit 1' "$MADE/trees.$d.out" | cut -c1-600 | head -20 | grep . || head -c 1500 "$MADE/trees.$d.out"; return 1; }
    touch "$t/finished"; echo "tree $d: $(grep '^Says: .* read' "$MADE/trees.$d.out")"; return;; esac
  checked/start.sh "$t" "checked/programs/$m.hs" $names > "$MADE/trees.$d.out" 2>&1 || { echo "$d: $(head -c 1500 "$MADE/trees.$d.out")"; return 1; }
  # git keeps no empty folder
  hands=checked/proofs/$d; [ -d "$hands" ] || { hands=$t/none; mkdir -p "$hands"; echo "tree $d: nothing is by hand"; }
  checked/put.sh "$t" "$hands" >> "$MADE/trees.$d.out" 2>&1 || { echo "$d:"; { grep -A9 '^STOP' "$MADE/trees.$d.out" || tail -4 "$MADE/trees.$d.out"; } | cut -c1-600; return 1; }; grep '^note: .*in the hand file\|^note: the instance\|^note: the tool wrote\|^note: no file for' "$MADE/trees.$d.out"
  touch "$t/finished"; echo "tree $d: $(grep -c '^program ' "$t/antt/src/Program.antt") definitions"
}
trees() { # makes as many at a time as CPUS names, each on one of them
  # for all at once, so that no tree made from earlier texts counts if this step
  # is stopped
  export CPUS="${CPUS:-0}"; rm -rf "$MADE/zlib"; rm -f "$MADE"/trees/*/finished
  lists checked/proofs.list | cut -d' ' -f1 | xargs -P "$(echo "$CPUS" | tr , '\n' | wc -l)" --process-slot-var=SLOT -I@ "$kit/make.sh" -1 @; [ $? = 0 ] || return 1
  # a file of the library that no tree uses is not proved anywhere
  orders=$(lists checked/proofs.list | cut -d' ' -f1 | sed "s@.*@$MADE/trees/&/order@")
  unused=$(for f in checked/library/*.antt; do grep -qsF "/library/$(basename "$f") " $orders || basename "$f"; done)
  [ -z "$unused" ] || { echo "STOP: no tree of checked/proofs.list uses these files of checked/library/, so nothing proves them; each needs a program in checked/programs/ that uses it:" $unused; return 1; }
}

# a step runs again if what it is made from has changed: files, GHC's tree,
# or an earlier step; but not if a file elsewhere has changed that a program
# includes by CPP, which prove.sh notices
P="trusted/PrintCore.hs trusted/PrintNames.hs checked/PrintTypes.hs checked/PrintFields.hs checked/plugin.sh"
# without the files that nofib.sh, perhaps in another run, or an editor leaves
# there for a while
haskell() { find -L checked/programs -type f ! -name '.*' ! -name '*~' ! -name '#*' | LC_ALL=C sort; }
inputs() {
  case $1 in
    tools) echo trusted/Primitives.hs checked/Originals.hs checked/PrimTest.hs checked/Tool.hs checked/tool.sh trusted/Link.hs trusted/LinkFiles.hs checked/Linked.hs checked/machine/*.hs checked/HandTool.hs checked/Hand.hs checked/properties/Says.hs checked/Compare.hs;;
    plugin) echo $P;;
    library) echo "$MADE/stamps/plugin" trusted/print.sh;;
    primitives) echo trusted/primitives.rows "$MADE/stamps/tools" "$GHC_TREE/compiler/GHC/Builtin/primops.txt.pp";;
    check) echo trusted/primitives.rows trusted/cuts.core trusted/moved.modules checked/originals.record "$MADE/stamps/tools" "$MADE/stamps/library";;
    programs) echo "$MADE/stamps/tools" "$MADE/stamps/plugin" trusted/link.sh trusted/cuts.core trusted/moved.modules checked/core.sh checked/programs.list $(haskell) "$MADE/stamps/library" "$MADE/stamps/primitives";;
    trees) echo "$MADE/rattle" trusted/*.antt "$MADE/stamps/tools" "$MADE/stamps/plugin" trusted/link.sh trusted/cuts.core trusted/moved.modules checked/*.py checked/*.sh checked/tree/*.antt checked/library/*.antt checked/proofs.list $(haskell) checked/machine/Machine.hs checked/machine/Machine.kinds checked/proofs/*/*.antt checked/properties/*.hs checked/properties/stated.py checked/properties/tree.sh checked/properties/texts.sh checked/properties/of.sh checked/properties/wanted.sh checked/properties/tree/*.antt checked/zlib/types.antt "$MADE/stamps/library" "$MADE/stamps/primitives";;
  esac
}
# with the names, since the name of a handwritten text is the name of a module
stamp() { { grep GHC "$revisions"; sha256sum $(inputs "$1") | sed "s@  $MADE/@  MADE/@; s@  $GHC_TREE/@  GHC_TREE/@"; } | sha256sum; }
if [ "$1" = -1 ]; then export CPUS=$(echo "$CPUS" | cut -d, -f$((SLOT + 1))); taskset -cp "$CPUS" $$ > /dev/null; one_tree "$2"; exit; fi
if [ "$1" = accept ] || [ "$1" = also ]; then how=$1; shift; checked/on "$MADE/tools/tool" $how "$GHC_TREE" "$kit" "$MADE/library" "$@"; exit; fi
same=; [ "$1" != same ] || { same=1; shift; }; grep '^Rattle ' "$revisions" | cmp -s - "$MADE/rattle" || grep '^Rattle ' "$revisions" > "$MADE/rattle"
for s in ${*:-tools plugin library primitives check programs trees}; do
  case $s in tools | plugin | library | primitives | check | programs | trees) ;; *) echo "STOP: there is no step $s"; exit 2;; esac
  [ "$s" != trees ] || [ ! -d "$MADE/trees" ] || checked/project.sh "$MADE"/trees/*/
  now=$(stamp "$s")
  if [ "$(cat "$MADE/stamps/$s" 2>/dev/null)" = "$now" ]; then echo "== $s: as it was"; continue; fi
  [ ! "$same" ] || { echo "the step $s is out of date"; exit 1; }
  # there is no stamp while the step works, and then the stamp is that of the
  # texts with which it began: so the step runs again after it stopped, or if a
  # text changed in the meantime
  rm -f "$MADE/stamps/$s"; begin=$(date +%s); echo "== $s"; "$s" || { echo "stopped at the step $s"; exit 1; }
  echo "$now" > "$MADE/stamps/$s"; echo "   $(($(date +%s) - begin)) s"
done
# for a release only MADE has it: the kit follows the tree
[ "$same" ] || [ -f "$GHC_TREE/revision" ] || cp "$MADE/revisions" revisions
