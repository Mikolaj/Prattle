#!/bin/sh
# usage: checked/check.sh DIR MODULE... ; checks DIR/antt/src/MODULE.antt and
# shows its holes. With `all` as MODULE it checks the whole tree, without the
# cache, and refuses holes.
# The last line is `STALE: ..`, with an error, if the Haskell of DIR has changed
# since start.sh printed its Core: what AnTT accepts then is about the old
# source. The same happens if this cannot be determined, see from.sh.
# A line that ends with `from the cache ON TRUST ..` is about a file that AnTT
# accepted before and did not check again.
[ $# -gt 1 ] || { sed -n 2,9p "$0"; exit 2; }  # without a MODULE nothing would be checked, and the output would look like that of a check that passes
kit=$(cd "$(dirname "$0")" && pwd); dir=$(cd "$1" && pwd) || exit 2; shift
export ANTT_CACHE_DIR="$dir/cache"
antt=${ANTT:-$kit/../antt-target/release/antt}
cd "$dir/antt" || exit 2; bad=0
stale() { x=$("$kit/from.sh" since "$dir"); [ -z "$x" ] || { echo "STALE: $x; run start.sh and put.sh again"; bad=1; }; }
if [ "$1" = all ]; then "$kit/on" -t 1200 "$antt" check --no-cache -j 1 src; code=$?; stale; [ $code != 0 ] || code=$bad; exit $code; fi
for m in "$@"; do
  "$kit/on" -t 300 "$antt" check --allow-holes -j 1 $STEPS "src/$m.antt" > "$dir/out/$m.log" 2>&1; code=$?
  grep -v 'nothing in this file uses\|DependsOnUnadmitted\|^$\|note: refused' "$dir/out/$m.log" | sed "s@^src/@@" | cut -c1-"${WIDTH:-1500}" | head -"${LINES_:-60}"
  echo "$m: exit $code"; [ $code = 0 ] || bad=1
done
stale; exit $bad
