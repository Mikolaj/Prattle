#!/bin/sh
# usage: checked/from.sh DIR FILE.hs | FOLDER..
#        checked/from.sh DIR modules
#        checked/from.sh keep DIR
#        checked/from.sh compare LIST DIR FILE.hs | FOLDER.. | modules
#
# The first form prints what a tree of start.sh is made from, as lines with
# a hash and a name. For FILE.hs this is the plugin that make.sh made last;
# core.sh, which calls GHC; FILE.hs and those modules beside it or in programs/
# whose Core is in DIR, .hs or .lhs; their .hs-boot files; what CPP includes in
# them; and their types in AnTT. It ends with an error if one of these is not
# the text that GHC read. For FOLDERs it is the handwritten files there and in
# library/; a FOLDER that does not exist has none. The name of a handwritten
# file is hashed too, since it is the name of a module. start.sh and put.sh save
# this list in DIR, and properties/tree.sh replaces that of put.sh.
#
# `modules` prints the same for the modules of DIR, except those of the kit and
# those that the linker, shapes.py, codes.py and said.py write. put.sh saves it
# as modules.sums in DIR, and properties/tree.sh, which makes some more modules,
# replaces it. So a module that differs later was changed only in DIR.
#
# `keep` copies each such module that exists to DIR/out/NAME.yours, renames an
# older copy to NAME.yours.~1~, and says so. put.sh, properties/tree.sh and
# make.sh run it before they remove modules.
#
# `compare` prints the names for which LIST, a list that was saved like this,
# has a line that differs from the current one, or has no line. It prints
# nothing if nothing has changed. prove.sh and properties/verdicts.py use it.
kit=$(cd "$(dirname "$0")" && pwd)
if [ "$1" = compare ]; then list=$2; shift 2; [ -f "$list" ] || { echo "unknown, since the list is missing"; exit; }; "$0" "$@" | diff "$list" - | sed -n 's/^[<>] [^ ]* *//p' | sort -u | paste -sd' ' -; exit; fi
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
    text "$f.kinds"
    included=$(grep -aos 'addDependentFile "[^"]*"' "$hi" | cut -d'"' -f2)
    while read -r i; do [ ! "$i" ] || text "$i" || { echo "there is no file $i, which $f includes" >&2; code=1; }; done <<EOF
$included
EOF
  done; exit $code
fi
