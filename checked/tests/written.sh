#!/bin/bash
# usage: checked/tests/written.sh texts | order | provers ; runs Written.hs
# through the tool that writes hand files.
# `texts`: put.sh without hand files, its message about each function, and
# each plain function compared with GHC; also the case of the theorem of one
# function, a hand file with a wrong code, for which clause.py has to say what
# is wrong, a script that dies, and names that two things would have in AnTT.
# `provers`: the same for the functions of Stopped.hs, where three provers
# stopped.
# `order`: which functions get a file, and with which words, and what
# loop/clauses.py makes of a function that calls itself through an instance.
kit=$(cd "$(dirname "$0")/../.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); hs=$kit/checked/tests/Written.hs; [ "$1" != provers ] || hs=$kit/checked/tests/Stopped.hs; d=$made/tmp/written.$1; bad=0; export PYTHONDONTWRITEBYTECODE=1
no() { echo "NOT AS IT SHOULD BE: $1"; bad=1; }
begin() { "$kit/checked/start.sh" "$d" "$hs" "$@" > "$d/start" 2>&1 || { echo "STOP: start.sh"; tail -3 "$d/start"; exit 1; }; }
# WHAT, the expected lines of `order`, the hand files ; a file of library/ is
# given by its name only
order() {
  said=$(python3 "$kit/checked/skeleton.py" "$d" order "${@:3}" 2>&1 | sed "s@^$kit/checked/library/@@; s@^$d/@@" | tr '\n' ';'); [ "$said" = "$2" ] || no "$1: $said"; }
# for the file rows: runs put.sh without hand files, and checks each line
rows() {
  begin $(cut -d' ' -f1 "$d/rows"); "$kit/checked/put.sh" "$d" "$d/none" > "$d/put" 2>&1 || { echo "STOP: put.sh"; tail -3 "$d/put" | cut -c1-600; exit 1; }
  while IFS='|' read -r n says compared inputs; do
    n=${n% }; said=$(sed -n "s/^note: the tool wrote the file of z\`$n: \([^:]*\): its plain.*/ \1 /p; s/^note: no file for z\`$n,.* tried: \(.*\);$/ \1 /p" "$d/put"); [ "$said" = "$says" ] || no "$n: the tool says$said"
    [ "$inputs" ] || continue; echo "$inputs" | sed 's/^ //; s/; /\n/g' > "$d/inputs"; "$kit/checked/compare.sh" "$d" "$hs" "$n" "$d/inputs" > "$d/compared" 2>&1; grep -q "${compared% }" "$d/compared" || { no "$n beside GHC"; head -5 "$d/compared" | cut -c1-300; }
  done < "$d/rows"; }
rm -rf "$d"; mkdir -p "$d/none"
case $1 in
  provers)
    cat > "$d/rows" <<'E2'
mistake | accepted, with the clause as the plain function | 2 inputs, 0 different, 0 outside | (Left True); (Right 3)
mistakes | accepted, with the clause as the plain function | 2 inputs, 0 different, 0 outside | [] (Left True); [Left False,Right (-3)] (Right "ab")
sizes | accepted, with the clause as the plain function |
tops | accepted, with the clause as the plain function |
starts | accepted, with the clause as the plain function | 2 inputs, 0 different, 0 outside | []; [1,(-2),3]
average | accepted (partial) | 2 inputs, 0 different, 0 outside | []; [("a",5),("",(-7)),("b",1)]
firstOf | accepted (partial) | 3 inputs, 0 different, 0 outside | 0 [1]; 2 [5,6]; 1 []
largest | accepted (partial) | 3 inputs, 0 different, 0 outside | 8 [1,3,2]; 9 [1,3,2]; 0 [(-1),(-1)]
inserted | accepted, with the clause as the plain function | 2 inputs, 0 different, 0 outside | 2 [1,2,3] "dcba"; 0 [] ""
rightOnes | accepted, with the clause as the plain function | 2 inputs, 0 different, 0 outside | [] []; [Left True,Right 3,Right 4] [Right "a",Left 5]
taken | accepted (partial) | 2 inputs, 0 different, 0 outside | 2 [5,6,7] 1 "ab"; (-1) [1] 3 "ab"
counted | accepted (partial) | 2 inputs, 0 different, 0 outside | [] ""; [7,8] "abc"
E2
    rows; d=$d/ordered; mkdir -p "$d"; begin ordered; grep -q '^  Data_OldList`actualSort: .*; NO FILE for it, as for each `sort`' "$d/start" || no "a loop for which there is no file and the tool has no text";;
  texts)
    # NAME | the message of the tool | the output of compare.sh for these inputs
    # | the inputs
    cat > "$d/rows" <<'E2'
count | accepted (rounds), `throws` where the rounds of count end | 5 inputs, 0 different, 0 outside | 0; 1; 5; 12; (-3)
prime | accepted (rounds), `throws` where the rounds of prime end | 10 inputs, 0 different, 0 outside | 0; 1; 2; 4; 7; 25; 29; 49; 53; (-3)
signs | accepted | 2 inputs, 0 different, 0 outside | []; [0,1,(-1),5,(-7)]
reduced | accepted | 2 inputs, 0 different, 0 outside | []; [0,1000000006,1000000007,1000000010,(-4)]
doubled | accepted (rounds), `throws` where the rounds of doubled end | 8 inputs, 0 different, 2 outside | 0; 7; 8; 15; 20; 31; 32; 40
halved | accepted (rounds), `throws` where the rounds of halved end | 6 inputs, 0 different, 3 outside | 0; (-7); (-8); (-20); (-32); 3
again | accepted | 4 inputs, 0 different, 0 outside | [] []; [] ["a","b","a"]; ["b"] ["a","b"]; [""] ["a","ab"]
twoMore | accepted (partial), `throws` where the rounds of doubled end | 8 inputs, 0 different, 2 outside | 0; 7; 8; 15; 20; 31; 32; 40
dealt | accepted (partial), `throws` where the rounds of doubled end | 4 inputs, 0 different, 0 outside | [] []; [Mark 5 'a'] ["b"]; [Mark 5 'a', Mark 0 'a'] []; [Mark 5 'a'] ["b", "a"]
noted | accepted, with the clause as the plain function | 3 inputs, 0 different, 0 outside | 3 []; (-4) ["a","bc"]; 0 [""]
E2
    rows
    python3 "$kit/checked/said.py" "$d" "$d/none" dealt > "$d/said" 2>&1; (cd "$d/antt" && "$kit/checked/on" -t 300 "${ANTT:-$kit/antt-target/release/antt}" check src/CaseDealt.antt > "$d/case" 2>&1) || { no "the case of a function that calls one function at two types"; grep ': [A-Z][A-Za-z]*:' "$d/case" | cut -c1-300 | head -5; }
    mkdir "$d/hands"; printf -- '-- by hand: secondOf\nsecondOf_type = _ ⇒ _ ⇒ _ ⇒ to (any 2)\n' > "$d/hands/secondOf.antt"; d=$d/wrong; mkdir -p "$d"; begin secondOf; "$kit/checked/put.sh" "$d" "$d/../hands" > "$d/put" 2>&1
    grep -hq '^secondOf-is: why `unfinished`: a value of the type any 1 is used where one of the type any 2 is expected$' "$d/out/EqSecondOf.put" || { no "the reason for a wrong code"; grep -h unfinished "$d/out/EqSecondOf.put" | cut -c1-300; }
    grep -q '^note: secondOf-is: `unfinished` is in the clause' "$d/put" || no "put.sh does not report that the clause has \`unfinished\`"
    # functions for which the tool finds no hand file, or once found none: it
    # has to say why
    d=$made/tmp/written.$1/stuck; mkdir -p "$d/none" "$d/hands"; hs=$d/Stuck.hs; cat > "$hs" <<'E2'
module Stuck where
infixr 5 $+
-- | An operator whose name has the sign of those that GHC makes, and that calls itself.
($+) :: [Int] -> Int -> [Int]
xs $+ y = case xs of { [] -> [y]; x : r -> x : (r $+ y) }
onePlus :: [Int] -> [Int]
onePlus xs = xs $+ 1
bit :: Int -> Int
bit n = if n > 3 then n - 3 else n + 1
-- | Its text is refused, and no end of it throws.
bitten :: [Int] -> [Int] -> [Int]
bitten xs ys = go xs
 where
  go [] = ys
  go (a : as) = case bit (bit (bit (bit (bit (bit (bit (bit (bit (bit (bit (bit (bit (bit a))))))))))))) of { 0 -> go as; x -> x : go as }
-- | Two that call each other, so that neither has a file, and a million calls, too many for a clause.
here, there :: Int -> Int
here n = if n > 1000000 then n else there (n + 1)
there n = if n < 0 then 0 else here n
twice :: [Int] -> [Int]
twice xs = case here 0 of { 7 -> xs; x -> x : xs }
-- | A loop with the name of its function, whose clause is too long to show; that of the function is not.
merge :: [Int] -> [Int] -> [Int]
merge xs ys = merge xs
 where
  merge [] = ys
  merge (a : as) = case here 0 of { 7 -> merge as; x -> (a + x) : merge as }
E2
    begin onePlus bitten twice merge; "$kit/checked/put.sh" "$d" "$d/none" > "$d/put" 2>&1 || { no "put.sh over functions without a text"; tail -3 "$d/put" | cut -c1-600; }
    grep -q '^note: the tool wrote the file of z`$+: accepted: ' "$d/put" || no "an operator with \$ in its name, which is a loop"
    grep -q '^note: no file for z`bitten, .*refused by AnTT: ' "$d/put" && ! grep '^note: no file for z`bitten,' "$d/put" | grep -q '(partial' || no "a proof that is refused, of a function that never throws: the tool tries it with \`partial\`"
    grep -A9 '^note: no file for z`twice,' "$d/put" | grep -q '^  z`here has a loop and no file' || no "put.sh does not report why the clause of a function has no end"
    echo '-- by hand: merge' > "$d/hands/merge.antt"; "$kit/checked/put.sh" "$d" "$d/hands" > "$d/put.merge" 2>&1; tail -1 "$d/out/EqMerge.put" | grep -q '^EqMerge: exit [01], holes: ?clause in `merge_merge-is`' || { no "a loop with the name of its function: the clause of the function is put at the loop"; tail -1 "$d/out/EqMerge.put"; }
    # if a script dies at a dictionary, that says nothing about the dictionary
    d=$made/tmp/written.$1/dies; mkdir -p "$d/kit" "$d/none"; hs=$d/Dies.hs; printf 'module Dies where\nsame :: [Int] -> [Int] -> Bool\nsame a b = a == b\n' > "$hs"; begin same
    cp -r "$kit/trusted" "$kit/checked" "$kit/loop" "$d/kit/"; sed -i '0,/^import .*/s//&\nif sys.argv[2] == "EqEqListIntDict": raise RuntimeError("planted")/' "$d/kit/checked/clause.py"; "$d/kit/checked/start.sh" "$d" "$hs" same > "$d/start" 2>&1
    MADE=$made "$d/kit/checked/put.sh" "$d" "$d/none" > "$d/put" 2>&1; grep -q '^STOP: the dictionary z`$dEq: a script ended with 1' "$d/put" && grep -q 'RuntimeError: planted' "$d/put" || { no "a script that dies at a dictionary"; cut -c1-200 "$d/put" | tail -3; }
    # words of Own.antt that a constructor must not have, and constructors and
    # types that would have the same name in AnTT
    d=$made/tmp/written.$1/words; mkdir -p "$d/none"; hs=$d/Words.hs; printf 'module Words where\ndata Edit = Subst Char Char | Sym | Built | Steps | Improve Edit | Of | TT | CC | Absurd\nedited :: Edit -> Edit\nedited e = case e of { Subst a b -> Subst b a; TT -> CC; x -> x }\n' > "$hs"
    begin edited; "$kit/checked/put.sh" "$d" "$d/none" > "$d/put" 2>&1; grep -q '^note: the tool wrote the file of z`edited: accepted' "$d/put" || { no "constructors with the words of Own.antt"; tail -2 "$d/put" | cut -c1-300; }
    for x in 'AB|data Key = AB | Ab|f :: Key -> Key|the constructors AB and Ab' 'Http|data HTTP = P Int; data Http = Q Int|f :: HTTP -> Http; f (P n) = Q n|the types HTTP and Http'; do
      IFS='|' read -r n a b c e <<< "${x/ | Ab/ @ Ab}"; printf 'module Words where\n%s\n%s\n' "${a/@/|}" "$b" | sed 's/; /\n/g' > "$hs"; [ "$n" != AB ] || echo 'f x = case x of { AB -> Ab; Ab -> AB }' >> "$hs"
      "$kit/checked/start.sh" "$d" "$hs" f > "$d/start" 2>&1 && no "$c: nothing stops"; grep -q "^STOP: $c .*would have the same name in AnTT" "$d/start" || { no "$c: there is no message about it"; tail -2 "$d/start" | cut -c1-200; }; done;;
  order)
    begin flat deep firstLine alike both; grep -q '^  fork_ : ' "$d/antt/src/Own.antt" || no "a constructor with the name of a function that nothing reaches: $(grep '^  fork' "$d/antt/src/Own.antt")"
    said=$(sed -n 's/^  \([^ ]*\): .*it is given to \(.*\) itself, to be printed with .partial.$/\1 \2/p' "$d/start" | tr '\n' ';'); [ "$said" = 'z`flat Base`foldr;z`deep Base`foldr;' ] || no "which functions the plan marks to be printed with \`partial\`, as \`order\` has it below: $said"
    rest='+ z`$c==_2;+ z`alike;+ z`inTwo helper;+ z`both;'
    order "nothing by hand" 'append.antt Base`++ open;+ Base`foldr partial;+ z`flat;+ z`deep;break.antt List`break;+ z`firstLine;'"$rest"; mkdir "$d/hands"; printf -- '-- by hand: flat partial\nfrom Deep.EqFoldr program use foldr_at\n' > "$d/hands/flat.antt"; order "an entry by hand for foldr" 'append.antt Base`++ open;hands/flat.antt z`flat partial;+ z`deep;break.antt List`break;+ z`firstLine;'"$rest" "$d/hands/flat.antt"
    printf 'Base`foldr\nz`flat\n' > "$d/partial"; ANTT=/bin/true python3 "$kit/checked/skeleton.py" "$d" flat > "$d/print" 2>&1; [ "$(cat "$d/partial")" = 'Base`foldr' ] || no "the marks of a function that is printed again without \`partial\`: $(tr '\n' ' ' < "$d/partial")"
    # what the step `take` leaves for a program of nofib, as if this module were
    # one: for each function its program, name and kind, and what stops it,
    # which is empty here
    s=$d/survey.made at=$d/survey.made/matrix/nofib/Written; mkdir -p "$at"; for x in library primitives.core tools stamps; do ln -s "$made/$x" "$s/$x"; done; cp -r "$d/build" "$at/"; echo Written > "$at/main"; printf 'Written\tWritten:alike\tfunction\t\t\n' > "$at/facts"
    said=$(MADE=$s python3 "$kit/loop/clauses.py" 1 1 2>&1 | tail -1); [ "$said" = "1 functions; every part has a clause: 1 ; the function itself has one: 1" ] || no "clauses.py: $said";;
  *) sed -n 2,11p "$0"; exit 2;;
esac
[ $bad = 0 ] && echo "written: done"; exit $bad
