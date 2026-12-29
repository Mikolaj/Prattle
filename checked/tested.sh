#!/bin/sh
# usage: checked/tested.sh NAME ; for a function of checked/programs/ that is a
# second version of another one: compares the results of both versions on many
# inputs. It runs checked/versions/NAME.hs, which has the first version and
# takes the second one from the current program.
# The last line of that program is `the same on N texts, with M different
# answers`, or with another word for `texts`. With no text, or with fewer than
# two answers, it has compared nothing, and this script ends with an error, as
# it does if the two differ.
# This is no proof: prove.sh runs it for a tree that proofs.list marks with
# `tested NAME`, and counts the tree separately. The modules of the program are
# used without their export lists.
[ $# = 1 ] || { sed -n 2,12p "$0"; exit 2; }
kit=$(cd "$(dirname "$0")" && pwd); f=$kit/versions/$1.hs; [ -f "$f" ] || { echo "there is no $1.hs in checked/versions/"; exit 1; }
made=$(cd "${MADE:-$kit/../made}" && pwd); t=$made/tmp/tested.$1.$$; mkdir -p "$t"; trap 'rm -rf "$t"' EXIT
for i in $(sed -n 's/^import \(qualified \)\{0,1\}\([A-Za-z0-9_]*\).*/\2/p' "$f"); do [ ! -f "$kit/programs/$i.hs" ] ||
  python3 -I -c 'import re, sys; s = open(sys.argv[1]).read(); print(re.sub(r"(?m)^module\s+(\S+?)\s*\([\s\S]*?\)\s*where\b", r"module \1 where", s, count=1))' "$kit/programs/$i.hs" > "$t/$i.hs"; done
"$kit/on" "${GHC_TREE:-$kit/../../ghc}/_build/stage1/bin/ghc" -XGHC2024 -XMultiWayIf -package-env - -clear-package-db -global-package-db -v0 -w -O1 -i"$t:$kit/programs" -outputdir "$t/o" -o "$t/main" "$f" > "$t/said" 2>&1 || { echo "GHC refuses versions/$1.hs: $(head -c 400 "$t/said")"; exit 1; }
"$kit/on" -t 300 "$t/main" > "$t/said" 2>&1; code=$?; last=$(tail -n 1 "$t/said" | cut -c1-300); [ $code = 0 ] || { echo "$1: ${last:-nothing was said}; exit $code"; exit 1; }
echo "$last" | grep -qx 'the same on [1-9][0-9]* [a-z]*, with \([2-9]\|[1-9][0-9][0-9]*\) different answers' && echo "$1: $last" || { echo "$1: NOT COMPARED: the last line of versions/$1.hs does not say that both are the same on at least one text, with at least two different answers: $last"; exit 1; }
