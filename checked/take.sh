#!/bin/sh
# usage: checked/take.sh DIR EqNAME FILE 'NAME [turns] [rounds] [partial]
# [chars] [open] [unbounded]' [A=W...] ; the reverse of put.sh: writes to FILE
# the handwritten parts of DIR/antt/src/EqNAME.antt.
# It finds them by a comparison with the first print, DIR/out/EqNAME.first,
# which was left there by skeleton.py, or by put.sh for a hand file with only
# its first line. W is the name in FILE for the function A that is passed on,
# such as walk_arg1=walk_next.
[ $# -ge 4 ] || { sed -n 2,8p "$0"; exit 2; }
kit=$(cd "$(dirname "$0")" && pwd); dir=$1; m=$2; out=$3; line=$4; shift 4
[ -f "$dir/out/$m.first" ] || { echo "STOP: there is no printed file of $m without a handwritten file, $dir/out/$m.first, to compare it with: skeleton.py makes one, and so does put.sh from a hand file that has only its first line"; exit 1; }
"$kit/on" "${MADE:-$kit/../made}/tools/hand" take "-- by hand: $line" "$dir/antt/src/$m.antt" "$dir/out/$m.first" "$out" "$@" && echo "$out"
