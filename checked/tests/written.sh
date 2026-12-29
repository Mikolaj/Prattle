#!/bin/bash
# usage: checked/tests/written.sh texts | order | provers
#
# Tests the script that writes hand files, on Written.hs.
#
# `texts` runs put.sh without handwritten files. It checks what put.sh reports
# for each function, and compares each plain function with GHC. It also checks
# the case of the theorem of one function, and a hand file with a wrong code,
# for which clause.py has to say what is wrong. `provers` does the same for
# Stopped.hs, the functions on which three provers got stuck, without these last
# two checks.
#
# `order` checks which functions get a file, and with which words, and what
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
    grep -q '^note: secondOf-is: `unfinished` is in the clause' "$d/put" || no "put.sh does not report that the clause has \`unfinished\`";;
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
  *) sed -n 2,14p "$0"; exit 2;;
esac
[ $bad = 0 ] && echo "written: done"; exit $bad
