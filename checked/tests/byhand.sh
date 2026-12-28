#!/bin/bash
# usage: checked/tests/byhand.sh [FOLDER] ; checks whether GHC returns the
# values that were written by hand beside the cases of the test modules of
# FOLDER, by default this one. In a list whose name begins with `each_said`
# or `t_said` each number says whether this is so for one case, and has to be
# 1. Other tests compare the machine with GHC, and would pass where both are
# wrong. Only GHC runs here.
kit=$(cd "$(dirname "$0")/../.." && pwd); cd "${1:-$kit/checked/tests}" || exit 2; ghc=${GHC_TREE:-$kit/../ghc}/_build/stage1/bin/ghc; all=0 bad=0
for f in $(grep -l '^\(each\|t\)_said[A-Za-z]* *\(,.*\)\{0,1\}::' ./*.hs); do
  names=$(sed -n '/^\(each\|t\)_[A-Za-z, _]*::/s/::.*//p' "$f" | tr -s ' ,' '\n\n' | grep '^\(each\|t\)_said'); n=$(echo "$names" | wc -l); all=$((all + n))
  line=$("$kit/checked/on" -T 120 "$ghc" -XGHC2024 -package-env - -w -v0 -ignore-dot-ghci -e "Prelude.mapM_ (\\(n, x) -> Prelude.putStrLn (n Prelude.++ (if Prelude.not (Prelude.null x) Prelude.&& Prelude.all (Prelude.== 1) x then \" fits\" else \": \" Prelude.++ Prelude.show x))) [$(echo "$names" | sed 's/.*/("&", &)/' | paste -sd,)]" "$f" 2>&1)
  fits=$(echo "$line" | grep -c ' fits$'); [ "$fits" = "$n" ] || { bad=$((bad + n - fits)); echo "$f:"; echo "$line" | grep -v ' fits$' | head -5; }
done
echo "by hand: $all lists, $bad with a value that GHC does not give"
[ "$all" -gt 0 ] && [ "$bad" = 0 ]
