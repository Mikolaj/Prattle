#!/bin/sh
# usage: checked/from.sh DIR FILE.hs | FOLDER..
#
# Prints a hash of what a tree of start.sh is made from: of FILE.hs, those
# modules beside it or in programs/ whose Core is in DIR, and their types in
# AnTT; or of the handwritten files of the FOLDERs and those of library/.
# start.sh and put.sh save it in DIR, and properties/tree.sh replaces that of
# put.sh. prove.sh checks whether it is still the same.
kit=$(cd "$(dirname "$0")" && pwd)
if [ -d "$2" ]; then shift; for d; do cat "$d"/*.antt; done; cat "$kit"/library/*.antt; else
  for c in "$1"/build/*.core; do f=$(basename "$c" .core | tr . /); for x in "$f.hs" "$f.kinds"; do for d in "$(dirname "$2")" "$kit/programs"; do [ ! -f "$d/$x" ] || { cat "$d/$x"; break; }; done; done; done
fi | sha256sum
