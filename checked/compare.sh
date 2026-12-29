#!/bin/sh
# usage: checked/compare.sh DIR FILE.hs NAME INPUTS
#
# Runs the function NAME of FILE.hs with GHC, and its plain function with
# `antt nf`, on the same inputs, and compares the results. DIR is a project of
# start.sh that has the Eq file of NAME. This needs MADE/tools/hand.
#
# Each line of INPUTS has the arguments of one call, in Haskell: 12 (-18). A
# difference is an error, except where `ok` is false or where both throw, which
# counts as outside `ok`. It is also an error if no input is inside.
#
# A type variable stands for `Natural`, with its instance of `Eq`, `Ord` or
# `Num`. A function over a class of the program is compared at an instance. An
# argument that is a function is given by a name, for which INPUTS has two
# lines, one for each side: `haskell half = \x -> div x 2` and `antt half = λ
# x. x / 2`. The first one can use the names of the program. If the type of
# NAME ends in a newtype of the program around a function, such as `Step a` for
# `[Natural] -> ..`, the arguments of that function follow those of NAME.
[ $# = 4 ] || { sed -n 2,18p "$0"; exit 2; }
kit=$(cd "$(dirname "$0")" && pwd); dir=$(cd "$1" && pwd); hs=$(realpath "$2"); name=$3; given=$(realpath "$4"); made=$(cd "${MADE:-$kit/../made}" && pwd); t=$dir/try/$3; m=$(basename "$hs" .hs)
rm -rf "$t"; mkdir -p "$t/hs"; touch "$dir/out/types"
eq=$(python3 "$kit/skeleton.py" "$dir" module "$name"); x=$(sed -n 's/^abbrev pub \([^ ]*\)_F : .*/\1/p' "$dir/antt/src/$eq.antt" | tail -1)
# the modules of the program without their export lists, so that their types can
# be shown
modules=$(cd "$dir/build" && ls *.types | sed 's/\.types$//')
for i in $modules; do python3 -c 'import re, sys; s = open(sys.argv[1]).read(); print(re.sub(r"(?m)^module\s+(\S+?)\s*\([\s\S]*?\)\s*where\b", r"module \1 where", s, count=1))' "$(dirname "$hs")/$i.hs" > "$t/hs/$i.hs"; done
python3 "$kit/shown.py" "$dir" "$eq" "$x" "$t/hs" "$t/types" "$m.$name" > "$t/shown" || exit 1
f=$(head -1 "$t/shown"); shown=$(sed 1d "$t/shown")
tool=$made/tools/hand; "$kit/on" "$tool" haskell "$f" "$modules" "$shown" "$given" "$t/hs/Main.hs" && "$kit/on" "$tool" antt "$eq" "$x" "$dir/antt/src/$eq.antt" "$t/types" "$given" "$t/Try.antt" || exit 1
(cd "$t/hs" && "$kit/on" "${GHC_TREE:-$kit/../../ghc}/_build/stage1/bin/ghc" -XGHC2024 -XMultiWayIf -package-env - -clear-package-db -global-package-db -v0 -w -O0 -dynamic -outputdir "$t/o" -o "$t/main" Main.hs && "$kit/on" "$t/main" > "$t/ghc.out"); code=$?
rm -f "$t/main"; [ $code = 0 ] || exit 1  # nothing runs it again
# in a copy of the project: several functions of one tree may be compared at the
# same time
cp -r "$dir/antt" "$t/antt"; cp "$t/Try.antt" "$t/antt/src/"; echo "pub mod Try" >> "$t/antt/src/Lib.antt"
(cd "$t/antt" && ANTT_CACHE_DIR="$dir/cache" "$kit/on" "${ANTT:-$kit/../antt-target/release/antt}" nf src/Try.antt tried > "$t/antt.out" 2> "$t/antt.err"); code=$?
rm -rf "$t/antt"
[ $code = 0 ] || { echo "$name: antt nf:"; cat "$t/antt.out" "$t/antt.err" | cut -c1-500 | head -8; exit 1; }
echo "$name: $("$kit/on" "$tool" compare "$given" "$t/ghc.out" "$t/antt.out")"; "$kit/on" "$tool" compare "$given" "$t/ghc.out" "$t/antt.out" > /dev/null
