#!/bin/sh
# usage: checked/properties/tree.sh DIR MODULE
#
# Makes the tree of a module of properties, for example
# `checked/properties/tree.sh made/trees/treeprops TreeProps`. It has:
#
# - the Core of its properties p_NAME, linked;
# - the hand files of the program (checked/proofs/tree), of the connectives
# (properties/tree) and of the properties (checked/proofs/treeprops), except of
# those with a line `-- not proved: REASON` above them;
# - Says.antt, printed by the tool `says`: what each property says that got a
# plain function;
# - Proved.antt: the theorem on the machine for each property whose
# `p_NAME-holds` is in the module Holds.antt of the hand files;
# - Stated.antt, by stated.py: the same theorems, stated again.
#
# make.sh runs this script for the lines of proofs.list whose module is in
# ../properties/.
[ $# = 2 ] || { sed -n 2,18p "$0"; exit 2; }
here=$(cd "$(dirname "$0")" && pwd); kit=$(dirname "$here"); mkdir -p "$1"; dir=$(cd "$1" && pwd); m=$2; made=$(cd "${MADE:-$kit/../made}" && pwd)
of=$("$here/of.sh" "${m%Props}"); hands=$dir/hands
names=$("$here/wanted.sh" "$m"); texts=$("$here/texts.sh" "$m"); props=$(echo "$texts" | tail -1); mkdir -p "$hands"; find "$hands" -name "*.antt" -delete
# all in one folder, since GHC puts its dumps beside a source that it finds
# through a path of -i
mkdir -p "$dir/source"; cp "$kit"/programs/*.hs "$here"/Say.hs "$here"/Said.hs "$here/$m.hs" "$dir/source/"
"$kit/start.sh" "$dir" "$dir/source/$m.hs" $names || exit 1
# before a hand file is read, as in put.sh
"$kit/from.sh" "$dir" $texts > "$dir/from.texts"
# hand files for functions that this program does not use are left out
for f in $(for d in $texts; do [ "$d" = "$props" ] || ls "$d"/*.antt; done); do
  n=$(sed -n '1s/^-- by hand: \([^ ]*\).*/\1/p' "$f"); case $n in ''|*'`'*) k=$n;; *) k="$of\`$n";; esac
  # a function of a module that the program imports has the name of that module
  # in front
  grep -qF "program $k =" "$dir/antt/src/Program.antt" || case $n in ''|*'`'*) ;; *) k=$(awk -v n="$n" '$1 == "program" {i = index($2, "`"); if (i > 2 && substr($2, i + 1) == n) {print $2; exit}}' "$dir/antt/src/Program.antt");; esac
  needs=$(sed -n "1s/^-- needs: //p" "$f"); [ -z "$needs" ] || grep -q "^pub data $needs " "$dir/antt/src/Own.antt" || continue
  [ -z "$n" ] && { [ "$f" = "${f#"$here"}" ] || cp "$f" "$hands/"; continue; }
  if [ -n "$k" ] && grep -qF "program $k =" "$dir/antt/src/Program.antt"; then sed "1s/^-- by hand: [^ ]*/-- by hand: $(printf %s "$k" | sed 's/[\/&\\]/\\&/g')/; s/z\`/$of\`/g" "$f" > "$hands/$(basename "$f")"; opened="$opened $hands/$(basename "$f")"; fi
done
for f in "$props"/*.antt; do
  n=$(sed -n '1s/^-- by hand: \([^ ]*\)\( .*\)*$/\1/p' "$f"); [ "$(basename "$f")" = Holds.antt ] || ! grep -qF "program z\`$n =" "$dir/antt/src/Program.antt" || cp "$f" "$hands/"; done
# a plain function that a hand file of the program declares is made unfoldable
# in this tree, so that Holds.antt can prove something about it; a definition
# that states an equation is a lemma and stays as it is
python3 - $opened <<'P'
import re, sys
def opened(s):
    g = lambda m: m[0] if '\u2261' in m[0] or m[1] and not m[2] else f'{m[1]}unfoldable pub {m[3]}'
    return re.sub(r"(?m)^((?:  )?)(pub )?([a-z][\w']* :.*(?:\n(?:  )+ .*)*)", g, s)
for f in sys.argv[1:]:
    # a block of definitions that call each other is opened as a whole
    parts = re.split(r'(?m)^( *)mutual\n((?:\1 +\S.*\n|\n)*)', open(f).read())
    open(f, 'w').write(''.join(opened(p) if i % 3 == 0 else f'{p}unfoldable mutual\n' if i % 3 == 1 else re.sub(r"(?m)^( +)([a-z][\w']* :)", r'\1pub \2', p) for i, p in enumerate(parts)))
P
# a hand file with its first line only: the kit uses the clause as the plain
# function
for n in $names; do grep -qsx -- "-- by hand: $n\( .*\)*" "$hands"/*.antt || echo "-- by hand: $n" > "$hands/$n.antt"; done
"$kit/from.sh" keep "$dir" || exit 1; rm -f "$dir/antt/src/Holds.antt" "$dir/antt/src/Says.antt" "$dir/antt/src/Proved.antt" "$dir/antt/src/Stated.antt"
"$kit/put.sh" "$dir" "$hands" || exit 1
# with the modules that are made below, after put.sh; also if this script stops
trap '"$kit/from.sh" "$dir" modules > "$dir/modules.sums"' EXIT
# put.sh has seen the hand files as they were changed for this tree
mv "$dir/from.texts" "$dir/from.hands"
"$kit/on" "$made/tools/says" "$dir" "$props/Holds.antt" $names || exit 1
[ ! -f "$props/Holds.antt" ] || cp "$props/Holds.antt" "$dir/antt/src/"
python3 "$here/stated.py" "$dir" write $names || exit 1
(cd "$kit" && python3 -c 'import sys, codes; codes.library_file(sys.argv[1])' "$dir")
WIDTH=700 LINES_=30 "$kit/check.sh" "$dir" Says $([ ! -f "$dir/antt/src/Holds.antt" ] || echo Holds Proved Stated)
