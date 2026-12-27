#!/bin/sh
# usage: checked/madeof.sh [programs]
#
# Prints the files that every tree is made from, one name on each line, relative
# to the top of the kit. This is the only such list: make.sh and put.sh use
# it to check whether a tree is up to date, and loop/written.py to check its
# trees. The effect of a file of checked/programs/, of a hand file or of a line
# of a list on a single tree is determined by make.sh. `programs`: prints the
# files of checked/programs/.
cd "$(dirname "$0")/.." || exit 2; made=${MADE:-$PWD/made}
# without the files that nofib.sh, perhaps in another run, or an editor leaves
# there for a while
programs() { find -L checked/programs -type f ! -name '.*' ! -name '*~' ! -name '#*' | LC_ALL=C sort; }
[ "$1" != programs ] || { programs; exit; }
{ echo "$made/rattle" "$made/stamps/plugin" "$made/stamps/library" "$made/primitives.core"
  echo trusted/*.antt trusted/cuts.core trusted/moved.modules checked/tree/*.antt checked/library/*.antt checked/zlib/types.antt
  # the scripts that make a tree
  echo checked/madeof.sh checked/on checked/start.sh checked/core.sh checked/from.sh checked/project.sh checked/put.sh checked/check.sh checked/names.py checked/codes.py checked/shapes.py checked/rec.py checked/skeleton.py checked/infer.py checked/clause.py checked/Shut.antt checked/writes.py loop/antt.py loop/place.py
  echo checked/properties/stated.py checked/properties/tree.sh checked/properties/source.sh checked/properties/texts.sh checked/properties/of.sh checked/properties/wanted.sh checked/properties/kinds.sh
  # the tools that a tree needs, as source and compiled: `make.sh trees`
  # compiles none, so it may use old ones
  echo trusted/link.sh trusted/Link.hs trusted/LinkFiles.hs checked/Linked.hs checked/HandTool.hs checked/Hand.hs checked/Compare.hs checked/properties/Says.hs checked/tool.sh "$made/tools/link" "$made/tools/hand" "$made/tools/says"
  # files that CPP may include, in whichever program
  programs | grep -v '\.l\{0,1\}hs$\|\.l\{0,1\}hs-boot$\|\.kinds$'; find -L checked/machine checked/properties -maxdepth 1 -name '*.h' | LC_ALL=C sort; } | tr ' ' '\n'
