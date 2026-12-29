#!/bin/bash
# usage: checked/tests/unending.sh texts | faults ; runs Unending.hs through the
# kit. `texts`: which of its functions start.sh recognises as making an infinite
# list, what the tool that writes hand files makes of each without a hand file,
# and a comparison of some with GHC. `faults`: a `repeat` and an `iterate` of
# GHC's library that do something else, a handwritten plain function that is
# wrong, and a list about whose rest nothing is known.
kit=$(cd "$(dirname "$0")/../.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); hs=$kit/checked/tests/Unending.hs; d=$made/tmp/unending.$1; bad=0; export PYTHONDONTWRITEBYTECODE=1
no() { echo "NOT AS IT SHOULD BE: $1"; bad=1; }
begin() { "$kit/checked/start.sh" "$d" "$hs" "$@" > "$d/start" 2>&1 || { echo "STOP: start.sh"; tail -3 "$d/start"; exit 1; }; }
rm -rf "$d"; mkdir -p "$d/none"
case $1 in
  texts)
    cat > "$d/rows" <<'E2'
firsts | accepted (endless), with the clause as the plain function | 3 inputs, 0 different, 0 outside | 3; 0; (-2)
part | accepted (endless unbounded) |
cut | accepted (endless unbounded) |
has | accepted (endless map=0), with the clause as the plain function |
cells | accepted (endless), with the clause as the plain function | 3 inputs, 0 different, 0 outside | 3 5; 0 1; 2 (-7)
endless | accepted (endless open rounds), `throws` where the rounds of endless end |
counts | accepted (endless partial), `throws` where the rounds of endless end |
inFront | accepted, with the clause as the plain function | 3 inputs, 0 different, 0 outside | 3 'x' "ab"; 0 'x' "ab"; (-2) 'x' ""
filledUp | accepted (endless), with the clause as the plain function | 4 inputs, 0 different, 0 outside | 3 'x' "ab"; 2 'x' "abc"; 0 'x' "ab"; (-2) 'x' ""
bars | accepted | 2 inputs, 0 different, 0 outside | []; [2,0,(-3),1]
everyOther | accepted (endless) | 3 inputs, 0 different, 0 outside | []; [5]; [5,6,7,8]
around | accepted (endless partial) | 4 inputs, 0 different, 0 outside | 5 [1,2]; 0 [1]; 3 []; (-1) [4]
table | accepted (endless map=0), with the clause as the plain function | 4 inputs, 0 different, 0 outside | [5,6,7] 2; [5,6,7] 3; [] 0; [5] (-1)
front | accepted (endless), with the clause as the plain function |
given | accepted (endless rounds), `throws` where the rounds of given end |
oneOf | accepted (partial) | 3 inputs, 0 different, 2 outside | [1,5,2]; []; [1,2]
merged | accepted | 2 inputs, 0 different, 0 outside | [1,4] [2,3,9]; [] [7]
alike | accepted, with the clause as the plain function |
E2
    b=$(date +%s); begin $(cut -d' ' -f1 "$d/rows") thrown many; s=$(($(date +%s) - b)); [ $s -lt $((60 * ${SLOW:-1})) ] || no "start.sh takes $s seconds"
    said=$(sed -n 's/^  z`\([^ ]*\): .*it makes an infinite list, and gets the word `endless`.*/\1/p' "$d/start" | sort | paste -sd' ' -); [ "$said" = "around cells counts cut endless everyOther filledUp firsts front given has part table" ] || no "which functions make an infinite list: $said"
    said=$(python3 "$kit/checked/skeleton.py" "$d" module 'z`$c=='); [ "$said" ] && [ "$said" = "${said#*[!A-Za-z_]}" ] || no "the file of a method whose name ends like the start of a choice such as \`map=0\`: $said"
    "$kit/checked/put.sh" "$d" "$d/none" > "$d/put" 2>&1 || { echo "STOP: put.sh"; tail -3 "$d/put" | cut -c1-600; exit 1; }
    while IFS='|' read -r n says compared inputs; do
      n=${n% }; said=$(sed -n "s/^note: the tool wrote the file of z\`$n: \([^:]*\): its plain.*/ \1 /p; s/^note: no file for z\`$n,.* tried: \(.*\);$/ \1 /p" "$d/put"); [ "${said% }" = "${says% }" ] || no "$n: the tool says$said"
      [ "$inputs" ] || continue; echo "$inputs" | sed 's/^ //; s/; /\n/g' > "$d/inputs"; "$kit/checked/compare.sh" "$d" "$hs" "$n" "$d/inputs" > "$d/compared" 2>&1; grep -q "${compared% }" "$d/compared" || { no "$n beside GHC"; head -5 "$d/compared" | cut -c1-300; }
    done < "$d/rows";;
  faults)
    put() { "$kit/checked/put.sh" "$d" "$1" > "$d/put" 2>&1; }
    begin filledUp upwards behind; put "$d/none" || no "nothing planted: $(tail -1 "$d/put" | cut -c1-300)"
    mkdir "$d/wrong" "$d/vague"
    printf -- '-- by hand: upwards endless open\n\nupwards_type = _ ⇒ to endless\n\nupwards n = endless (from_by n (pos 2))\n\nunfolding from_by\nupwards-more n (m, _) good = (suc n, omega, upwards-is (upwards_after n) m)\n' > "$d/wrong/upwards.antt"
    put "$d/wrong"; grep -q 'AnTT refuses EqUpwards:$' "$d/put" || no "a plain function by hand with the wrong numbers: $(tail -1 "$d/put" | cut -c1-300)"
    sed -i 's/pos 2/pos 1/' "$d/wrong/upwards.antt"; put "$d/wrong" && grep -q '^EqUpwards: exit 0, holes: $' "$d/put" || no "a plain function by hand with the right numbers: $(tail -1 "$d/put" | cut -c1-300)"
    printf -- '-- by hand: behind endless open\n\nbehind_type = _ ⇒ _ ⇒ to endless\n' > "$d/vague/behind.antt"; put "$d/vague"; grep -hq '^note: behind: the rest of a list is not known: it is `unfinished` in the clause' "$d/out/EqBehind.put" || { no "a list where nothing is known about the rest"; grep -h '^behind\|^note\|^Eq' "$d/out/EqBehind.put" | cut -c1-300 | head -5; }
    d=$d/both; mkdir -p "$d/none"; hs=$kit/checked/refused/Unending.hs; begin twoKinds; python3 "$kit/checked/skeleton.py" "$d" order 2>&1 | grep -q '^note: z`twoKinds gives List`unsafeTake an infinite list and a finite one; ' || no "one loop used at finite and at infinite lists: there is no message"; d=${d%/*} hs=$kit/checked/tests/Unending.hs
    # GHC's functions are changed in a separate library
    m=$d/made; mkdir -p "$m/library"; for x in "$made"/*; do case ${x##*/} in library | tmp | trees) ;; *) ln -s "$x" "$m/";; esac; done; for x in "$made"/library/*; do ln -s "$x" "$m/library/"; done; mkdir -p "$m/tmp" "$m/trees"; f=GHC.Internal.List.core
    planted() { # WHAT, a sed script, NAME, the file that AnTT has to refuse
      rm "$m/library/$f"; sed "$2" "$made/library/$f" > "$m/library/$f"; ! cmp -s "$m/library/$f" "$made/library/$f" || { no "$1: not planted"; return; }
      d=$d/$4; mkdir -p "$d/none"; MADE=$m begin "$3"; MADE=$m put "$d/none"; grep -q "AnTT refuses $4:$" "$d/put" || no "$1: $(tail -1 "$d/put" | cut -c1-300)"; d=${d%/*}; }
    planted "a repeat whose elements are exceptions" 's/^\(`repeat = (lam (letrec (def (app (app (con 1) \)(var 1)/\1raise/' filledUp EqRepeatEndless
    hs=$kit/checked/programs/Endless.hs; planted "an iterate that begins with the second element" 's/^\(`iterate = (lam (lam (app (app (con 1) \)(var 0))/\1(app (var 1) (var 0)))/' iterates EqIterateEndless;;
  *) sed -n 2,7p "$0"; exit 2;;
esac
[ $bad = 0 ] && echo "unending: done"; exit $bad
