#!/bin/sh
# usage: checked/start.sh DIR FILE.hs NAME... ; makes DIR (new) with the Core
# of the NAMEs of FILE.hs and of everything that they call, linked, and an AnTT
# project over it.
# FILE.hs may import other modules beside it; a name from such a module is given
# as MODULE:NAME. It prints which functions need a file, callees first.
# Run it again with the same DIR after a change of FILE.hs or of the
# names: Program, Mono and Own are made again, your files stay. It needs the
# files that make.sh makes.
[ $# -ge 3 ] || { sed -n 2,9p "$0"; exit 2; }
kit=$(cd "$(dirname "$0")" && pwd); file=$(realpath "$2"); mkdir -p "$1/build" "$1/out"; dir=$(cd "$1" && pwd); shift 2; m=$(basename "$file" .hs)
# so no old program is left if GHC or the linker stops
rm -f "$dir/antt/src/Program.antt"
FLAGS="-ddump-ds -dsuppress-all -dsuppress-uniques -ddump-to-file -dumpdir $dir/build/" "$kit/core.sh" "$dir" "$file" || exit 1
"$kit/project.sh" "$dir" || exit 1
"$kit/from.sh" "$dir" "$file" > "$dir/from.program"
# the types of the program that AnTT already has
rm -f "$dir/kinds"; [ ! -f "${file%.hs}.kinds" ] || cp "${file%.hs}.kinds" "$dir/kinds"
cp "$kit"/../trusted/*.antt "$kit"/tree/*.antt "$dir/antt/src/"
"$kit/../trusted/link.sh" --quiet --kit "$dir" "$m" "$@" && python3 "$kit/shapes.py" "$dir" && python3 "$kit/skeleton.py" "$dir" plan
