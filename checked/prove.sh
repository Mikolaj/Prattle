#!/bin/sh
# usage: checked/prove.sh [TREE...]
#
# Checks trees that make.sh put together, by default all of proofs.list.
#
# First it checks that a tree is about the right machine and Core: its files of
# trusted/ and of tree/ are those of the kit, and Program, Mono and Own are what
# the linker and shapes.py write now.
#
# Then AnTT checks each tree in full, without the cache and without holes, and
# assumed.py checks in AnTT's report whether any module of the tree, printed,
# handwritten or from the kit, assumes something. The script reports each
# theorem that has the word `conditional` in proofs.list as conditional.
kit=$(cd "$(dirname "$0")" && pwd); made=$(cd "${MADE:-$kit/../made}" && pwd); antt=${ANTT:-$kit/../antt-target/release/antt}; bad=0; proved=0 under=
same() { [ ! -e "$1" ] && [ ! -e "$2" ] || cmp -s "$1" "$2" || { echo "  $d: $(basename "$2") is another one than $3"; ok=0; }; }
for d in ${*:-$(grep -v '^#' "$kit/proofs.list" | cut -d' ' -f1)}; do
  t=$made/trees/$d; src=$t/antt/src; [ -f "$t/finished" ] || { echo "$d: make.sh did not finish this tree: run ./make.sh trees"; bad=1; continue; }
  read -r by_hand case_ <<EOF
$(grep "^$d " "$kit/proofs.list" | sed -n 's/# *$/# ?/; s/.*# *//p')
EOF
  case "$by_hand|$case_" in '|' | *.*'|conditional') ;; *) echo "$d: behind the # in proofs.list has to stand MODULE.THEOREM conditional"; bad=1; continue;; esac
  conditional=; [ "$case_" != conditional ] || conditional="; CONDITIONAL: only under the claims before each arrow of $by_hand, which are not proved here"
  ok=1; new=$made/tmp/prove.$d; read -r _ m names <<EOF
$(grep "^$d " "$kit/proofs.list")
EOF
  names=${names%%#*}
  for f in "$kit"/../trusted/*.antt "$kit"/tree/*.antt; do [ "${f##*/}" = Mono.antt ] || same "$f" "$src/${f##*/}" "that of the kit"; done
  rm -rf "$new"; mkdir -p "$new/out" "$new/antt/src"; cp "$kit/tree/Mono.antt" "$new/antt/src/"; cp -r "$t/build" "$new/"; rm -f "$new/build/linked.json"; [ ! -f "$t/kinds" ] || cp "$t/kinds" "$new/"; "$kit/project.sh" "$new"
  "$kit/../trusted/link.sh" --quiet --kit "$new" "$(basename "$m")" $names > "$new/out/link" 2>&1 && "$kit/on" python3 "$kit/shapes.py" "$new" >> "$new/out/link" 2>&1 || { echo "  $d: the linker:"; tail -3 "$new/out/link"; ok=0; }
  for f in Program Mono Own; do same "$new/antt/src/$f.antt" "$src/$f.antt" "the linker and shapes.py write now"; done; rm -rf "$new"
  (cd "$t/antt" && ANTT_CACHE_DIR="$t/cache" "$kit/on" -t 1200 "$antt" report --no-cache -j 1 src > "$t/out/report.json" 2> "$t/out/report.err"); code=$?
  rests=$("$kit/on" python3 "$kit/assumed.py" "$t/out/report.json" "$src") || [ $code != 0 ] || code=1
  [ $ok = 1 ] || [ $code != 0 ] || code=1
  echo "$rests" | sed -n 's/^ASSUMED/  &/p'; echo "$d: exit $code; $(echo "$rests" | tail -1)$conditional"
  if [ $code != 0 ]; then bad=1; "$kit/check.sh" "$t" all > "$t/out/all.txt" 2>&1; grep ': [A-Z][A-Za-z]*:' "$t/out/all.txt" | cut -c1-300 | head -3
  elif [ "$conditional" ]; then under="$under $d"; else proved=$((proved + 1)); fi
done
echo "$proved proved${under:+; conditional, not proved:$under}"
exit $bad
