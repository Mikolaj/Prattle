#!/bin/sh
# usage: machine/states.sh
#
# Compares the states of trusted/Machine.antt and of Machine.hs, step by step,
# as text, on the tests of Tests.hs: the fixed programs, 250 random ones run for
# 60 steps, and random start states. AnTT prints its states once (antt nf), in
# some minutes, and they are kept in MADE/machine/antt.states.
#
# usage: machine/states.sh agree
#
# Compares with the kept states only. MACHINE=FOLDER takes Core.hs, Machine.hs
# and Int64.hs from there (faults.py).
here=$(cd "$(dirname "$0")" && pwd); kit=$(cd "$here/../.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); w=$made/machine; COUNT=250; LONG=60; o=$w/${MACHINE:+faulty.}states
mkdir -p "$w/antt/src" "$o.o"; cd "$w" || exit 2
"$kit/checked/on" "${GHC_TREE:-$kit/../ghc}/_build/stage1/bin/ghc" -XGHC2024 -package-env - -w -O0 -v0 "-i${MACHINE:-$here}:$here" -outputdir "$o.o" -o "$o" "$here/States.hs" || { echo "does not compile"; exit 1; }
if [ "$1" != agree ]; then
  "$kit/checked/on" "$o" antt $COUNT $LONG > antt/src/Tests.antt || exit 1
  r=$(realpath "${RATTLE_TREE:-$kit/../rattle}"); cp "$kit"/trusted/Core.antt "$kit"/trusted/Int64.antt "$kit"/trusted/Machine.antt antt/src/
  echo "{\"name\": \"Deep\", \"mounts\": {\"std\": \"$r/antt/lib\", \"native\": \"$r/antt/lib/native\", \"RattleIntegers\": \"$r/rattle/logic/semantics/integers\"}, \"native-extensions\": [\"nat\"]}" > antt/antt-project.json
  printf 'pub mod Core\npub mod Int64\npub mod Machine\npub mod Tests\n' > antt/src/Lib.antt; : > antt.new; cd antt || exit 2
  for p in $(grep -o '^part[0-9]* :' src/Tests.antt | cut -d' ' -f1); do
    ANTT_CACHE_DIR=$w/cache "$kit/checked/on" "${ANTT:-$kit/antt-target/release/antt}" nf --whole -j 1 src/Tests.antt "$p" > ../part 2> ../part.err || { echo "$p: exit $?"; head -c 1500 ../part ../part.err; exit 1; }
    sed -E 's/Deep\.[A-Za-z0-9]+\.//g; s/ ∷ /\n/g' ../part | grep -v '^\[\]$' >> ../antt.new
  done
  cd .. && mv antt.new antt.states
fi
"$kit/checked/on" "$o" $COUNT $LONG < antt/src/Tests.antt > "$o.hs" || { echo "exit $?"; exit 1; }
echo "$(wc -l < antt.states) states of AnTT"; cmp antt.states "$o.hs" && echo "the same"
