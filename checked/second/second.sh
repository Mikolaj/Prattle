#!/bin/bash
# usage: checked/second/second.sh files             the Core of the programs, the tests and the tools of the kit, printed by the printer and by a second one, Second.hs, whose author had not seen
#                                                   the first; C8 to C17 of DECISIONS.md were written in later by somebody who had read both. Do both write the same?
#        checked/second/second.sh library           the same for all modules of GHC's library that the kit prints
#        checked/second/second.sh file FILE.hs..    for these files
# A fault of the printer is in every statement, so no proof can show it. DECISIONS.md has what the second one decided by itself, and what it was told, PAGE.md; where both were told the same, they
# can be wrong together. For each definition that they print otherwise there is a line DIFFERENT; known.lines has the beginnings of those that are no fault. The last line has the sums. It
# needs the finished printer and the library of MADE; what it makes is in MADE/second.
here=$(cd "$(dirname "$0")" && pwd); kit=$(cd "$here/../.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd) || exit 2; out=$made/second; export GHC_TREE=$(realpath "${GHC_TREE:-$kit/../ghc}"); on=$kit/checked/on
ghc=$GHC_TREE/_build/stage1/bin/ghc first=$made/plugin/print-core.so; mkdir -p "$out/o" "$out/b"; stop() { echo "STOP: $1"; exit 2; }; [ -f "$first" ] || stop "there is no $first"
own="-XGHC2024 -package-env - -clear-package-db -global-package-db"
[ "$out/second.so" -nt "$here/Second.hs" ] || "$on" "$ghc" $own -Wall -package ghc -package bytestring -package containers -dynamic -shared -this-unit-id second-printer -outputdir "$out/o" -o "$out/second.so" \
  "$here/Second.hs" > "$out/log" 2>&1 || { head -20 "$out/log"; stop "the second printer is not made"; }
[ "$out/both" -nt "$here/Both.hs" ] || "$on" "$ghc" $own -v0 -O1 -outputdir "$out/b" -o "$out/both" "$here/Both.hs" || stop "Both.hs is not made"
known=$out/known; grep -v '^#' "$here/known.lines" > "$known"; [ -s "$known" ] || echo '# none' > "$known"
new() { grep '^DIFFERENT\|^ONLY\|^GHC refuses' "$1" | grep -vF -f "$known"; }
# the words for the second printer: string literals are addresses, and `containers` is printed too
words='\"addresses\",\"package=containers\"'
file() { # FILE.hs ; both printers in one run of GHC
  d=$out/files/$(echo "${1#"$kit/"}" | tr / .); rm -rf "$d"; mkdir -p "$d/1" "$d/2"
  (cd "$(dirname "$1")" && "$on" -T 300 "$ghc" $own -XMultiWayIf -O0 -w -no-link -fforce-recomp "-fplugin-library=$first;print-core;PrintCore;[\"$d/1\"]" \
    "-fplugin-library=$out/second.so;second-printer;Second;[\"$d/2\",$(echo "$words" | tr -d '\\')]" -i"$kit/trusted:$kit/checked:$kit/checked/programs:$kit/checked/properties:$kit/checked/tests:$kit/checked/machine" -outputdir "$d/o" "$(basename "$1")") > "$d/log" 2>&1 ||
    { echo "GHC refuses ${1#"$kit/"}: $(grep -v '^$' "$d/log" | head -3 | tr -s ' \n' ' ' | cut -c1-200)"; return; }
  "$out/both" "$d/1" "$d/2" | sed "s@^[0-9]* modules, @${1#"$kit/"}: &@"; }
case $1 in
file) shift; for f; do file "$(realpath "$f")"; done > "$out/said"; cat "$out/said"; [ -z "$(new "$out/said")" ] ;;
files)
  : > "$out/said"; n=0; cd "$kit" || exit 2
  # not Ruled.hs, at which the printer stops on purpose, nor what needs the packages of the tests
  for f in checked/programs/*.hs checked/tests/*.hs loop/programs/*.hs loop/programs/*/*.hs trusted/Link.hs trusted/LinkFiles.hs trusted/Primitives.hs checked/Tool.hs checked/HandTool.hs checked/machine/Main.hs checked/properties/*Props.hs; do
    [ "$f" != checked/tests/Ruled.hs ] || continue; n=$((n + 1)); file "$kit/$f" >> "$out/said"; done
  new "$out/said"; bad=$(new "$out/said" | wc -l); c=$(grep -c '^[^ ]*: [1-9][0-9]* modules, ' "$out/said")
  echo "second: $c of $n files printed by both, $bad definitions otherwise, $(grep -cF -f "$known" "$out/said") more that are known"; [ "$bad" = 0 ] && [ "$c" = "$n" ] ;;
library)
  l=$out/library; k=$out/kit; rm -rf "$l" "$k"; mkdir -p "$l/1" "$l/2" "$k/kit/trusted" "$k/kit/checked" "$k/made/plugin"; ln -s "$first" "$k/made/plugin/"; ln -s "$made/hi" "$k/made/hi"; cp "$on" "$k/kit/checked/"
  # print.sh calls the printer in one place: there the second one gets its place beside it
  python3 -I - "$kit/trusted/print.sh" "$k/kit/trusted/print.sh" "$out/second.so" "$words" <<'P' || stop "print.sh calls the printer in another way than this script knows"
import sys
s = open(sys.argv[1]).read()
for a, b in ((r'"-fplugin-library=$so;print-core;PrintCore;[\"$o\"]"', r'"-fplugin-library=$so;print-core;PrintCore;[\"$o/1\"]" "-fplugin-library=' + sys.argv[3] + r';second-printer;Second;[\"$o/2\",' + sys.argv[4] + ']"'), ('[ -f "$o/$m.core" ]', '[ -f "$o/1/$m.core" ]')):
    if s.count(a) != 1: sys.exit(1)
    s = s.replace(a, b)
open(sys.argv[2], 'w').write(s)
P
  chmod +x "$k/kit/trusted/print.sh"; MADE=$k/made "$k/kit/trusted/print.sh" "$l" $(cat "$made/library.list") > "$l/said" 2>&1; head -5 "$l/said"
  "$out/both" "$l/1" "$l/2" > "$out/said.library"; new "$out/said.library"; bad=$(new "$out/said.library" | wc -l); n=$(ls "$made/library" | grep -c '\.core$'); c=$(ls "$l/1" | grep -c '\.core$')
  echo "second, the library: $c of $n modules printed by both, $bad definitions otherwise: $(tail -n 1 "$out/said.library")"; [ "$bad" = 0 ] && [ "$c" = "$n" ] ;;
*) sed -n '2,9s/^# //p' "$0"; exit 2 ;;
esac
