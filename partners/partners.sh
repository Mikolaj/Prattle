#!/bin/sh
# usage: partners.sh [accept | ROW..] ; reads `rows.table`, checks each quoted
# contract, prints the definitions as Haskell, compares both sides in GHC and
# writes OUT/partners.md.
#
# With ROW.. it runs only these rows. `accept` replaces `record` by the verdicts
# of the last run. The exit status is 1 if a verdict differs from the one in
# `record`.
#
# RATTLE_TREE and GHC_TREE are the trees, CPUS the CPUs, with one job on each,
# and OUT is by default MADE/partners. All tools are run through `checked/on`.
set -u
here=$(cd "$(dirname "$0")" && pwd); kit=$(cd "$here/.." && pwd)
RATTLE_TREE=$(readlink -f "${RATTLE_TREE:-$kit/../rattle}"); GHC_TREE=$(readlink -f "${GHC_TREE:-$kit/../ghc}"); export MADE="${MADE:-$kit/made}"; OUT=${OUT:-$MADE/partners}; export LOOP="$OUT/loop"
CPUS=${CPUS:-$(sed -n 's/.*{CPUS:-\([0-9,-]*\)}.*/\1/p' "$kit/checked/on" | tail -1)}; export CPUS
if [ "${1:-}" = accept ]; then cp "$OUT/verdicts" "$here/record"; exit; fi
ghc="$GHC_TREE/_build/stage1/bin/ghc"; on="$kit/checked/on"; first=${CPUS%%[,-]*}
rm -rf "$OUT/rows"; mkdir -p "$OUT/rows" "$OUT/o" "$LOOP"
flags="-XGHC2024 -XBlockArguments -XMultiWayIf -package-env - -clear-package-db -global-package-db -w -O0"
for r in $(sed -n 's/^row //p' "$here/rows.table"); do mkdir -p "$OUT/rows/$r"; done
CPUS=$first "$on" "$ghc" $flags -i"$here" -outputdir "$OUT/o" "$here/RowsTool.hs" -o "$OUT/rows-tool" > "$OUT/ghc.log" 2>&1 || { cat "$OUT/ghc.log"; exit 2; }
"$OUT/rows-tool" split "$here/rows.table" "$OUT/rows" "$RATTLE_TREE/rattle/library" || exit 2
"$here/project.sh" "$RATTLE_TREE" "$OUT/specs" "$OUT"/rows/*/Inline.antt || exit 2

one() { # ROW, on the CPU that CPUS names
  d="$OUT/rows/$1"; [ -e "$d/refused" ] && { cp "$d/refused" "$d/result"; return; }
  names=; for f in $(cat "$d/print"); do
    case $f in lib/*) names="$names $RATTLE_TREE/antt/$f";; logic/*) names="$names $RATTLE_TREE/rattle/$f";; *) names="$names $OUT/specs/src/$(echo "$f" | sed 's|^\([a-z]*\)/specs/|\1/specs/|')";; esac; done
  if [ -e "$d/Inline.antt" ]; then m=$("$here/project.sh" name "$d/Inline.antt"); names="$names $OUT/specs/src/$m.antt:$(sed -n 's/^pub \([^ ]*\) :.*/\1/p' "$d/Inline.antt")"; fi
  if ! "$on" python3 "$kit/loop/antt2hs.py" - "$d/R.hs" --suffix R $(cat "$d/opts") $names > "$d/print.log" 2>&1; then
    sed -n '$s/^\(refused: \)*/refused the printer: /p' "$d/print.log" > "$d/result"; return; fi
  if ! "$on" "$ghc" $flags -dynamic -package containers -i"$d:$here:$kit/loop/haskell:$kit/checked/properties" -outputdir "$d/o" "$d/Main.hs" -o "$d/run" > "$d/ghc.log" 2>&1; then
    echo "refused GHC: $(grep -m1 -A2 'error' "$d/ghc.log" | tr '\n' ' ')" > "$d/result"; return; fi
  "$on" -t 300 "$d/run" > "$d/result" 2>&1 || echo "refused the comparison ended with $?: $(tail -1 "$d/result")" > "$d/result"
  rm -f "$d/run"  # nothing runs it again
}
rows=${*:-$(cat "$OUT/rows/names")}; n=$(echo "$CPUS" | tr ',' '\n' | wc -l); k=0
for c in $(echo "$CPUS" | tr ',' ' '); do
  ( i=0; CPUS=$c; export CPUS; for r in $rows; do [ $((i % n)) = $k ] && one "$r"; i=$((i + 1)); done ) & k=$((k + 1))
done; wait
[ $# -gt 0 ] && { for r in $rows; do echo "== $r"; cat "$OUT/rows/$r/result"; done; exit; }
rm -f "$OUT/verdicts"; "$OUT/rows-tool" report "$here/rows.table" "$OUT/rows" "Made by partners.sh, from Rattle $(git -C "$RATTLE_TREE" rev-parse --short HEAD) and GHC $("$ghc" --numeric-version), tree $(if [ -f "$GHC_TREE/revision" ]; then head -1 "$GHC_TREE/revision" | cut -c1-10; else git -C "$GHC_TREE" rev-parse --short HEAD; fi)." > "$OUT/partners.md" && mv "$OUT/rows/verdicts" "$OUT/verdicts"
sort "$OUT/verdicts" | cut -d: -f2 | sort | uniq -c
diff "$here/record" "$OUT/verdicts" && echo "as in the record"
