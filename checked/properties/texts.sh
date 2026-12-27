#!/bin/sh
# usage: checked/properties/texts.sh MODULE ; prints the folders with the hand
# files that the tree of checked/properties/MODULE.hs is made from: those of
# the program, those of the connectives, and those of the properties. For the
# program they are from its tree in proofs.list, if that has hand files, else
# from the first tree with a theorem about one of its functions, MODULE:NAME.
# tree.sh puts them together, and prove.sh checks with from.sh whether they are
# still the same.
here=$(cd "$(dirname "$0")" && pwd); kit=$(dirname "$here"); m=${1%Props}
of=$("$here/of.sh" "$m"); own=$(grep "^[^# ]* $of " "$kit/proofs.list" | cut -d' ' -f1)
# the program has no tree, or one without hand files
[ "$own" ] && [ -d "$kit/proofs/$own" ] || { other=$(grep "^[^# ]* [^#]* $of:" "$kit/proofs.list" | cut -d' ' -f1 | head -1); own=${other:-$own}; }; [ -z "$own" ] || echo "$kit/proofs/$own"
echo "$here/tree"; echo "$kit/proofs/$(echo "$m" | tr '[:upper:]' '[:lower:]')props"
