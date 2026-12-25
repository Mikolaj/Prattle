#!/bin/sh
# usage: checked/from.sh DIR FILE.hs | FOLDER
#
# Prints a hash of what a tree of start.sh is made from: of FILE.hs, those
# modules beside it whose Core is in DIR, and their types in AnTT; or of the
# handwritten files of FOLDER and those of library/. start.sh and put.sh save it
# in DIR, and prove.sh checks whether it is still the same.
kit=$(cd "$(dirname "$0")" && pwd)
if [ -d "$2" ]; then cat "$2"/*.antt "$kit"/library/*.antt; else
  for c in "$1"/build/*.core; do f=$(dirname "$2")/$(basename "$c" .core | tr . /); for x in "$f.hs" "$f.kinds"; do [ ! -f "$x" ] || cat "$x"; done; done
fi | sha256sum
