#!/bin/sh
# usage: checked/project.sh DIR.. ; writes AnTT's project file for each DIR, a
# folder of start.sh, unless it already has the right one for the current place
# of the kit.
# start.sh, make.sh, prove.sh and loop/clauses.py run this script each time: a
# folder made by a kit in another place, such as a worktree, names that place,
# and AnTT refuses all of it once the place is gone.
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
