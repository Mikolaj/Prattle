#!/bin/sh
# usage: checked/properties/tree.sh DIR MODULE
#
# Makes the tree of a module of properties, for example
# `checked/properties/tree.sh made/trees/treeprops TreeProps`. make.sh runs it
# for the lines of proofs.list whose module is in ../properties/. The tree has:
#
# - the Core of the properties p_NAME, linked;
# - the hand files of the program (checked/proofs/tree), of the connectives
# (properties/tree) and of the properties (checked/proofs/treeprops), except
# those of properties with a line `-- not proved: REASON` or `-- refuted` above
# them;
# - Says.antt, printed by the tool `says`: for each property that got a plain
# function, what the property says;
# - Proved.antt: the theorem about the machine for each property whose
# `p_NAME-holds` is in the module Holds.antt of the hand files;
# - Stated.antt, by stated.py: the same theorems stated again.
[ $# = 2 ] || { sed -n 2,17p "$0"; exit 2; }
here=$(cd "$(dirname "$0")" && pwd); kit=$(dirname "$here"); mkdir -p "$1"; dir=$(cd "$1" && pwd); m=$2; made=$(cd "${MADE:-$kit/../made}" && pwd)
hands=$dir/hands
names=$("$here/wanted.sh" "$m"); texts=$("$here/texts.sh" "$m"); props=$(echo "$texts" | tail -1)
# the program that the hand files are about: z`NAME is a function of it
of=$("$here/of.sh" "${m%Props}"); own=$(echo "$texts" | head -1); case $own in "$kit"/proofs/*) of=$(sed -n "s/^${own##*/} \([^ ]*\) .*/\1/p" "$kit/proofs.list");; esac
mkdir -p "$hands"; find "$hands" -name "*.antt" -delete
file=$("$here/source.sh" "$dir" "$m") || exit 1
# for from.sh: the original module, not the copy
"$kit/start.sh" "$dir" "$file" $names || exit 1; echo "$here/$m.hs" > "$dir/haskell"
# before a hand file is read, as in put.sh
"$kit/from.sh" "$dir" $texts > "$dir/from.texts"
# hand files for functions that this program does not use are left out
for f in $(for d in $texts; do [ "$d" = "$props" ] || ls "$d"/*.antt; done); do
  n=$(sed -n '1s/^-- by hand: \([^ ]*\).*/\1/p' "$f"); case $n in ''|*'`'*) k=$n;; *) k="$of\`$n";; esac
  # a function of a module that the program imports has the name of that module
  # in front
  grep -qF "program $k =" "$dir/antt/src/Program.antt" || case $n in ''|*'`'*) ;; *) k=$(awk -v n="$n" '$1 == "program" {i = index($2, "`"); if (i > 2 && substr($2, i + 1) == n) {print $2; exit}}' "$dir/antt/src/Program.antt");; esac
  needs=$(sed -n "1s/^-- needs: //p" "$f"); [ -z "$needs" ] || grep -q "^pub data $needs " "$dir/antt/src/Own.antt" || continue
  [ -z "$n" ] && { [ "$f" = "${f#"$here"}" ] && modules="$modules $f" || cp "$f" "$hands/"; continue; }
  if [ -n "$k" ] && grep -qF "program $k =" "$dir/antt/src/Program.antt"; then sed "1s/^-- by hand: [^ ]*/-- by hand: $(printf %s "$k" | sed 's/[\/&\\]/\\&/g')/; s/z\`/$of\`/g" "$f" > "$hands/$(basename "$f")"; opened="$opened $hands/$(basename "$f")"; fi
done
for f in "$props"/*.antt; do
  # `z`` in front of a name that the program has too
  n=$(sed -n '1s/^-- by hand: \([^ ]*\)\( .*\)*$/\1/p' "$f"); case $n in *'`'*) k=$n;; *) k="z\`$n";; esac
  [ "${f##*/}" != Holds.antt ] && grep -qF "program $k =" "$dir/antt/src/Program.antt" || continue
  [ ! -e "$hands/${f##*/}" ] || { echo "STOP: $f would replace the handwritten file of the program, or of a connective, that has the same file name: give it another name"; exit 1; }
  cp "$f" "$hands/"; done
# a handwritten module of the program is added if a hand file that is used
# imports it
new=$modules; while [ -n "$new" ]; do rest=$new new= left=
  for f in $rest; do if grep -qs "^from Deep\.$(basename "$f" .antt) " "$hands"/*.antt "$props/Holds.antt"; then sed "s/z\`/$of\`/g" "$f" > "$hands/${f##*/}"; new=again; else left="$left $f"; fi; done
  [ -z "$new" ] || new=$left; done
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
