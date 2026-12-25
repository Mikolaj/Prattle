#!/bin/sh
# usage: checked/take.sh DIR EqNAME FILE
#         'NAME [turns] [rounds] [partial] [chars] [open] [unbounded]' [A=W...]
#
# The reverse of put.sh: writes to FILE the handwritten parts of
# DIR/antt/src/EqNAME.antt. It finds them by a comparison with the first print
# of that file, which skeleton.py left in DIR/out/EqNAME.first. W is the word in
# FILE for the function A that is passed on, such as walk_arg1=walk_next.
[ $# -ge 4 ] || { sed -n 2,8p "$0"; exit 2; }
kit=$(cd "$(dirname "$0")" && pwd); dir=$1; m=$2; out=$3; line=$4; shift 4
"$kit/on" "${MADE:-$kit/../made}/tools/hand" take "-- by hand: $line" "$dir/antt/src/$m.antt" "$dir/out/$m.first" "$out" "$@" && echo "$out"
