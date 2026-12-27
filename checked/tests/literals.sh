#!/bin/sh
# usage: checked/tests/literals.sh ; checks what checked/Compare.hs accepts as
# an input of a plain function. GHC would accept any expression, but the program
# that reads the input for AnTT only literals and constructors: it has to refuse
# what it cannot read, or the two sides would be run on different inputs. For
# each input: the code of the argument, and what AnTT is given, or `refused`.
kit=$(cd "$(dirname "$0")/../.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); d=$made/tmp/literals; mkdir -p "$d"; bad=0; : > "$d/types"
while IFS='|' read -r input code want; do
  printf 'mod EqTried where\npub tried_type : Fun\ntried_type = %s ⇒ to nat\npub tried : ℕ → ℕ\n' "$code" > "$d/Eq"; printf '%s\n' "$input" > "$d/in"; rm -f "$d/out"
  if "$kit/checked/on" "$made/tools/hand" antt EqTried tried "$d/Eq" "$d/types" "$d/in" "$d/out" > "$d/said" 2>&1; then said=$(sed -n 's/^tried = .*, tried \(.*\)) \]$/\1/p' "$d/out")
  else said=$(grep -q 'STOP: this is neither a plain literal' "$d/said" && echo refused || head -1 "$d/said"); fi
  [ "$said" = "$want" ] || { echo "NOT AS IT SHOULD BE: $input is $said, not $want"; bad=1; }
done <<'E2'
[1,5]|(list nat)|[ 1, 5 ]
[1 .. 5]|(list nat)|refused
[1, 1 + 4]|(list nat)|refused
(-3)|int|(negsuc 2)
(1 + 2)|nat|refused
0x10|nat|refused
16 17|nat|refused
'x'|(box char)|120
'\n'|(box char)|10
'\65'|(box char)|65
'\x41'|(box char)|refused
(Just 3)|(maybe nat)|(some 3)
Nothing|(maybe nat)|none
E2
[ $bad = 0 ] && echo "literals: done"; exit $bad
