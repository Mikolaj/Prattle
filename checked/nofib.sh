#!/bin/sh
# usage: checked/nofib.sh
#
# Writes Board.hs, Move.hs, Puzzle.hs and Gcd.hs into checked/programs/ from
# GHC_TREE/nofib, GHC's suite of benchmarks. nofib states no license, so these
# programs are not in this repository, and the changes to them are given by line
# numbers. make.sh runs this script first. It stops at a text that differs from
# the one that the kit was written for.
#
# Board and Move are for the tests `chess` and `loop`; Move, Puzzle and Gcd are
# for the properties of Rook, Trips and Bezout.
kit=$(cd "$(dirname "$0")/.." && pwd); from=$(realpath "${GHC_TREE:-$kit/../ghc}")/nofib/spectral; to=$kit/checked/programs
[ -f "$from/gcd/Main.hs" ] || { echo "STOP: no $from/gcd/Main.hs; nofib is a separate repository, a submodule of GHC's: get it into this tree, as 'ci/run.sh' does for the tree that it makes"; exit 1; }
put() { # NAME SHA256 ; reads the text from stdin
  # writes only if the text differs: each proof runs this script, and somebody
  # else may have the folder open
  text=$(cat; echo .); text=${text%.}
  [ "$(printf %s "$text" | sha256sum)" = "$2  -" ] || { echo "STOP: $1.hs from $from is not the version that the kit is for"; exit 1; }
  printf %s "$text" | cmp -s - "$to/$1.hs" || { new=$(mktemp "$to/.$1.XXXXXX") && printf %s "$text" > "$new" && chmod 644 "$new" && mv "$new" "$to/$1.hs"; }
}
put Board 4a98f95e8b03091a82d336c4b3bd1a1182283607b2cdb03bf84caca8dd92765b < "$from/mate/Board.hs"
# its properties, RookProps.hs, are about rookmoves
sed '3s/) where$/, rookmoves) where/' "$from/mate/Move.hs" | put Move 28d600add765e93d1c3862960d0c939909191fec826bd163734d9fe88e9ec3fc || exit 1
sed '2s/.*/module Puzzle where/' "$from/puzzle/Main.hs" | put Puzzle dca6ed77238e0eadad163bf2e1adfaa97774fead74af549244fc5ccae17e8afd || exit 1
{ printf 'module Gcd (gcdE) where\n\n'; sed -n '47,59p' "$from/gcd/Main.hs" | sed 's/^gcdE :: .*/gcdE :: Integer -> Integer -> (Integer, Integer, Integer)/'; } |
  put Gcd 5956c20fe3242383ae6f935be23a93a5da64bcbca46dffc67d4e18c4b2ece77f
