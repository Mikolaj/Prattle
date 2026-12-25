#!/bin/sh
# usage: checked/nofib.sh
#
# Writes Board.hs, Move.hs, Puzzle.hs and Gcd.hs into checked/programs/ from
# GHC_TREE/nofib, GHC's benchmark suite. nofib states no license, so these
# programs are not in this repository. make.sh runs this script first. It stops
# if a source differs from the one for which the kit was written.
#
# Board and Move are for the tests `chess` and `loop`; Puzzle and Gcd are for
# proofs that are not here yet.
kit=$(cd "$(dirname "$0")/.." && pwd); from=$(realpath "${GHC_TREE:-$kit/../ghc}")/nofib/spectral; to=$kit/checked/programs
[ -f "$from/gcd/Main.hs" ] || { echo "STOP: no $from/gcd/Main.hs; nofib is a separate repository, a submodule of GHC's: get it into this tree, as 'ci/run.sh' does for the tree that it makes"; exit 1; }
put() { # NAME SHA256 ; reads the text from stdin
  new=$(mktemp "$to/.$1.XXXXXX") && cat > "$new"
  if ! echo "$2  $new" | sha256sum -c --status; then rm "$new"; echo "STOP: $1.hs from $from is not the version that the kit is for"; exit 1; fi
  if cmp -s "$new" "$to/$1.hs"; then rm "$new"; else chmod 644 "$new" && mv "$new" "$to/$1.hs"; fi
}
put Board 4a98f95e8b03091a82d336c4b3bd1a1182283607b2cdb03bf84caca8dd92765b < "$from/mate/Board.hs"
put Move 6a3600a96bd8e0f7f7a1c81058d07dddb0e1f437aeef74bb13ca960b651ba1a3 < "$from/mate/Move.hs"
sed 's/^module Main(main) where$/module Puzzle where/' "$from/puzzle/Main.hs" | put Puzzle dca6ed77238e0eadad163bf2e1adfaa97774fead74af549244fc5ccae17e8afd || exit 1
{ printf 'module Gcd (gcdE) where\n\n'; sed -n '/^-- gcdE x y ->/,/^ *(q,r) -> g /p' "$from/gcd/Main.hs" | sed 's/^gcdE :: .*/gcdE :: Integer -> Integer -> (Integer, Integer, Integer)/'; } |
  put Gcd 5956c20fe3242383ae6f935be23a93a5da64bcbca46dffc67d4e18c4b2ece77f
