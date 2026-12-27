#!/bin/sh
# usage: checked/properties/kinds.sh MODULE ; prints the name of the file
# `.kinds` for the tree of checked/properties/MODULE.hs, if there is one: that
# of the program whose hand files the tree uses (texts.sh). It says which types
# AnTT already has. tree.sh puts it beside the module, and from.sh checks
# whether it is still the same.
here=$(cd "$(dirname "$0")" && pwd); kit=$(dirname "$here"); first=$("$here/texts.sh" "$1" | head -1)
case $first in "$kit"/proofs/*) p=$(grep "^${first##*/} " "$kit/proofs.list" | cut -d' ' -f2); [ ! -f "$kit/programs/$p.kinds" ] || echo "$kit/programs/$p.kinds";; esac
