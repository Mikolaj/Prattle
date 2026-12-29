#!/bin/bash
# usage: checked/play/play.sh NAME
#
# Plays with a program of scenarios/, such as Payslip, or with Loan or
# WaterBill.
#
# usage: checked/play/play.sh PROGRAM.hs PROPERTIES.hs WISH
#
# Plays with any program. A line of the wish says `Module M, function f ::
# TYPE`; each of its examples, if any, is CALL, a line with =, ANSWER.
#
# Opens GHCi with the program, the customer's properties and QuickCheck, and a
# page that says what can be typed, for somebody who knows no Haskell. Lines may
# also come from a pipe, as in test.sh. The compiled files go into MADE/play. It
# needs the QuickCheck that `cabal build prattle-tests` builds.
here=$(cd "$(dirname "$0")" && pwd); kit=$(cd "$here/../.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd) || exit 2; out=$made/play; ghc=${GHC_TREE:-$kit/../ghc}/_build/stage1/bin/ghc
case $1 in
  *.hs) [ $# = 3 ] || { sed -n '2,15s/^# //p' "$0"; exit 2; }; program=$(realpath "$1") props=$(realpath "$2") wish=$(realpath "$3") ;;
  [A-Z]*) d=$kit/scenarios/$1; program=$d/$1.hs props=$d/$1Props.hs wish=$d/wish.txt
    [ -d "$d" ] || program=$kit/checked/programs/$1.hs props=$kit/checked/properties/$1Props.hs wish=$here/$1.txt ;;
  *) sed -n '2,15s/^# //p' "$0"; exit 2 ;;
esac
for f in "$program" "$props" "$wish"; do [ -f "$f" ] || { echo "there is no file $f"; exit 2; }; done
unset CHECKING; export LC_ALL=C.UTF-8; mkdir -p "$out/tool"; k=$kit/checked/properties; db=$("$k/db.sh" "$ghc") || exit 2
[ "$out/tool/tool" -nt "$here/PlayTool.hs" ] || "$kit/checked/on" "$ghc" -XGHC2024 -package-env - -clear-package-db -global-package-db -Wall -O0 -v0 -outputdir "$out/tool" -o "$out/tool/tool" "$here/PlayTool.hs" || exit 2
d=$out/$(echo "$program $props" | cksum | cut -d' ' -f1); mkdir -p "$d/o"; "$out/tool/tool" session "$wish" "$props" > "$d/Session.new" || exit 2
m=$(basename "$program" .hs); "$out/tool/tool" around "$wish" > "$d/$m.new"; sed "s/^module $m\b/module Original_/" "$program" > "$d/Original_.new"
for f in Session $m Original_; do cmp -s "$d/$f.new" "$d/$f.hs" || cp "$d/$f.new" "$d/$f.hs"; done
printf ':set prompt "\\n> "\n:set prompt-cont "| "\n:load Session\n:set -interactive-print=Play.answered\n:module Session\nimport Prelude hiding (all)\nhelp\n' > "$d/start.ghci"
flags=(-XGHC2024 -XMultiWayIf -package-env - -package-db "$db" -package QuickCheck -package template-haskell -package unix -package containers -w -O0
  -i"$d:$here:$k/harness:$(dirname "$program"):$(dirname "$props"):$k" -outputdir "$d/o" -fobject-code)
"$kit/checked/on" "$ghc" "${flags[@]}" -dynamic -v0 --make "$d/Session.hs" > "$d/log" 2>&1 || { echo "GHC refuses the program or the properties:"; head -20 "$d/log"; exit 1; }
# the word `quit` ends GHCi at once, since GHCi would take a regular exit for an
# error in the line and go on; so GHCi does not delete its temporary files
tmp=$(mktemp -d "$out/tmp.XXXXXX") && trap 'rm -rf "$tmp"' EXIT || exit 2
"$kit/checked/on" "$ghc" --interactive "${flags[@]}" -tmpdir "$tmp" -dynamic -v0 -ignore-dot-ghci -ghci-script "$d/start.ghci" 2> >("$out/tool/tool")
