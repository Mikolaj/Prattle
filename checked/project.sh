#!/bin/sh
# usage: checked/project.sh DIR..
#
# Writes for each DIR the project file of AnTT that start.sh uses, unless the
# one that is there is right for the current location of the kit. start.sh,
# make.sh and loop/clauses.py run this script each time: a folder that was made
# by a kit in another location, such as a worktree, refers to that location, and
# AnTT refuses the whole folder once the location is gone.
#
# The definitions of Rattle's example for zlib, which one proof is about, are
# copied from Rattle's tree into MADE, with the tables that Rattle's compiler
# would generate, zlib/types.antt.
kit=$(cd "$(dirname "$0")" && pwd); r=$(realpath "${RATTLE_TREE:-$kit/../../rattle}"); made=${MADE:-$kit/../made}; mkdir -p "$made"; z=$(cd "$made" && pwd)/zlib
project() { [ "$(cat "$1" 2> /dev/null)" = "$2" ] || echo "$2" > "$1"; }
text="{\"name\": \"Rattle\", \"mounts\": {\"std\": \"$r/antt/lib\", \"native\": \"$r/antt/lib/native\"}, \"native-extensions\": [\"nat\"]}"
# several runs may do this at once: the first one to finish renames its folder
# to this name
[ -d "$z" ] || {
  t=$(mktemp -d "$z.XXXXXX") && mkdir "$t/src" "$t/src/format" && cp -r "$r/rattle/examples/zlib/format/specs" "$t/src/format/specs" && cp "$kit/zlib/types.antt" "$t/src/format/" || exit 1
  project "$t/antt-project.json" "$text"; echo 'pub mod format' > "$t/src/Lib.antt"; printf 'pub mod types\npub mod specs\n' > "$t/src/format/Lib.antt"; mv -T "$t" "$z" 2> /dev/null || rm -r "$t"; }
project "$z/antt-project.json" "$text"  # Rattle may be in another place now
text="{\"name\": \"Deep\", \"mounts\": {\"std\": \"$r/antt/lib\", \"native\": \"$r/antt/lib/native\", \"RattleIntegers\": \"$r/rattle/logic/semantics/integers\", \"Rattle\": \"$z\"}, \"native-extensions\": [\"nat\"]}"
for dir; do
  mkdir -p "$dir/antt/src"; project "$dir/antt/antt-project.json" "$text"
done
