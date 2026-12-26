#!/bin/sh
# usage: checked/check.sh DIR MODULE...
#
# Checks DIR/antt/src/MODULE.antt and shows its holes. With `all` for MODULE it
# checks the whole tree without the cache, and refuses holes.
#
# A line that ends with `from the cache ON TRUST ..` is about a file that AnTT
# accepted before and has not checked again.
kit=$(cd "$(dirname "$0")" && pwd); dir=$(cd "$1" && pwd) || exit 2; shift
export ANTT_CACHE_DIR="$dir/cache"
antt=${ANTT:-$kit/../antt-target/release/antt}
cd "$dir/antt" || exit 2
if [ "$1" = all ]; then exec "$kit/on" -t 1200 "$antt" check --no-cache -j 1 src; fi
bad=0
for m in "$@"; do
  "$kit/on" -t 300 "$antt" check --allow-holes -j 1 $STEPS "src/$m.antt" > "$dir/out/$m.log" 2>&1; code=$?
  grep -v 'nothing in this file uses\|DependsOnUnadmitted\|^$\|note: refused' "$dir/out/$m.log" | sed "s@^src/@@" | cut -c1-"${WIDTH:-1500}" | head -"${LINES_:-60}"
  echo "$m: exit $code"; [ $code = 0 ] || bad=1
done
exit $bad
