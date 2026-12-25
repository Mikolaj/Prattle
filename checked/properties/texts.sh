#!/bin/sh
# usage: checked/properties/texts.sh MODULE
#
# Prints the folders with the handwritten files that the tree of
# checked/properties/MODULE.hs is made from: those of the program, if it has a
# tree in proofs.list, of the connectives, and of the properties. tree.sh puts
# them together, and prove.sh checks with from.sh whether they are still the
# same.
here=$(cd "$(dirname "$0")" && pwd); kit=$(dirname "$here"); m=${1%Props}
own=$(grep "^[a-z0-9]* $("$here/of.sh" "$m") " "$kit/proofs.list" | cut -d' ' -f1); [ -z "$own" ] || echo "$kit/proofs/$own"
echo "$here/tree"; echo "$kit/proofs/$(echo "$m" | tr '[:upper:]' '[:lower:]')props"
