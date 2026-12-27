#!/bin/sh
# usage: checked/from.sh DIR FILE.hs | FOLDER..
#
# Prints what a tree of start.sh is made from, one line with a hash and
# a name for each file. start.sh and put.sh leave this list in DIR, and
# properties/tree.sh replaces that of put.sh.
#
# With FILE.hs these are the plugin that make.sh made last; core.sh, which calls
# GHC; FILE.hs and the modules beside it or in programs/ whose Core is in DIR,
# .hs or .lhs; their .hs-boot files; the files that CPP includes in them; and
# their types in AnTT. It ends with an error if one of these is not the text
# that GHC read.
#
# With FOLDERs these are the hand files in them and in library/; a FOLDER that
# does not exist has none. The name of a hand file is a part of the list too,
# since it is the name of a module.
#
# usage: checked/from.sh DIR modules
#
# Prints the same for the modules of DIR, except those of the kit and those that
# the linker, shapes.py, codes.py and said.py write. put.sh leaves this list in
# DIR as modules.sums, and properties/tree.sh, which makes some more modules,
# replaces it. A module that differs from the list later was changed in DIR
# alone.
#
# usage: checked/from.sh keep DIR
#
# Copies each such module that exists to DIR/out/NAME.yours, leaves an older
# copy as NAME.yours.~1~, and says so. put.sh, properties/tree.sh and make.sh
# run it before they remove modules.
#
# usage: checked/from.sh since DIR
#
# Prints, in words with the names, which of the files that the Core of DIR
# is made from have changed since start.sh printed it: its Haskell, whose
# place start.sh leaves in DIR/haskell, the modules beside it, the printer,
# core.sh. It prints nothing if none has changed. If DIR has no file `haskell`,
# such as a tree made by an older start.sh, it says that. put.sh and check.sh
# run this, also for a tree that you made: if there is any output, put.sh stops
# at once, and check.sh checks the modules all the same and then ends with an
# error.
#
# usage: checked/from.sh compare LIST DIR FILE.hs | FOLDER.. | modules
#
# Prints the names whose lines in LIST, a file that was left in this way, differ
# from the current ones, also if one of the two lines is missing; it prints
# nothing if there is no difference. prove.sh and properties/verdicts.py run
# this.
kit=$(cd "$(dirname "$0")" && pwd)
if [ "$1" = compare ]; then list=$2; shift 2; [ -f "$list" ] || { echo "unknown, since the list is missing"; exit; }; "$0" "$@" | diff "$list" - | sed -n 's/^[<>] [^ ]* *//p' | sort -u | paste -sd' ' -; exit; fi
if [ "$1" = since ]; then
  [ -f "$2/haskell" ] || { echo "it is not known whether the Core in $2 is that of its Haskell, since the current start.sh did not make it: there is no file $2/haskell"; exit; }
  x=$("$0" compare "$2/from.program" "$2" "$(cat "$2/haskell")" 2> /dev/null); [ -z "$x" ] || echo "changed since start.sh printed the Core in $2: $x"; exit; fi
if [ "$1" = keep ]; then
  # without `compare`: another order of the list says nothing about a module
  [ ! -f "$2/modules.sums" ] || "$0" "$2" modules | grep -vxFf "$2/modules.sums" | while read -r _ m; do
    cp --backup=numbered "$2/antt/src/$m" "$2/out/$m.yours" || { echo "STOP: $2/antt/src/$m was changed, and it cannot be copied to $2/out/$m.yours"; exit 1; }
    echo "note: $m was changed after put.sh made it, or written there by hand; it was copied to $2/out/$m.yours"; done; exit; fi
if [ "$2" = modules ]; then
  cd "$1/antt/src" && for f in *.antt; do case $f in Program.antt | Own.antt | Lib.antt | Said* | Case[!a-z]*) ;; *) [ -e "$kit/../trusted/$f" ] || [ -e "$kit/tree/$f" ] || sha256sum "$f" 2> /dev/null;; esac; done | LC_ALL=C sort -k 2; exit; fi
hash() { sha256sum < "$1" | cut -d' ' -f1; }
if [ "$2" = "${2%.hs}" ]; then shift; for d in "$@" "$kit/library"; do sha256sum "$d"/*.antt 2> /dev/null | sed "s@  .*/@ $(basename "$d")/@"; done; else
  p=${MADE:-$kit/../made}/stamps/plugin; [ ! -f "$p" ] || echo "$(hash "$p") plugin"; echo "$(hash "$kit/core.sh") core.sh"
  code=0; beside=$(dirname "$2")
  # NAME.. ; prints the line of the first of these files that exists; GHC's
  # -ddump-hi has the MD5 hash of each source that it read, and it reads no
  # .kinds
  text() {
    # "": a file that CPP includes from elsewhere is given by its full path
    for d in "$beside" "$kit/programs" ""; do for x; do
      [ -f "$d/$x" ] || continue; echo "$(hash "$d/$x") $x"
      [ "$x" != "${x%.kinds}" ] || grep -qs "$(md5sum < "$d/$x" | cut -d' ' -f1)" "$hi" || { echo "$x is not the text that GHC read" >&2; code=1; }
      return 0; done; done; return 1; }
  for c in "$1"/build/*.core; do
    f=$(basename "$c" .core | tr . /); hi=$1/build/$f.dump-hi
    text "$f.hs" "$f.lhs" || { echo "there is no source of the module $f" >&2; code=1; }
    # without this line GHC did not read it
    ! grep -qs '^ *interface .*\[boot\]' "$hi" || text "$f.hs-boot" "$f.lhs-boot" || { echo "there is no .hs-boot of the module $f" >&2; code=1; }
    # for a module of properties these are the types of its program, which
    # tree.sh puts beside its copy of the module: the copy is used while the
    # tree is made, and later the file that kinds.sh names
    case $f in
      *Props) k=$("$kit/properties/kinds.sh" "$f"); x=$beside/$f.kinds; [ -f "$x" ] || x=$k; [ ! "$k" ] || echo "$(hash "$x") ${k##*/}";;
      *) text "$f.kinds";; esac
    included=$(grep -aos 'addDependentFile "[^"]*"' "$hi" | cut -d'"' -f2)
    while read -r i; do [ ! "$i" ] || text "$i" || { echo "there is no file $i, which $f includes" >&2; code=1; }; done <<EOF
$included
EOF
  done; exit $code
fi
