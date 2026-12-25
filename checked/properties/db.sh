#!/bin/sh
# usage: checked/properties/db.sh GHC ; prints the package database with the
# QuickCheck that cabal built with this GHC, as it does for the test program
# (prattle.cabal): QUICKCHECK_DB if it is set, else the first one in the folders
# of cabal
[ -z "$QUICKCHECK_DB" ] || { echo "$QUICKCHECK_DB"; exit; }
for d in "${CABAL_DIR:-$HOME/.cabal}" "$HOME/.local/state/cabal"; do for x in "$d/store/ghc-$("$1" --numeric-version)"*/package.db; do
  for q in "$x"/QuickCheck-*.conf; do [ ! -f "$q" ] || { echo "$x"; exit; }; done; done; done
echo "STOP: cabal has not built QuickCheck with $1: run 'cabal build prattle-tests', or set QUICKCHECK_DB to the package database that has it" >&2; exit 1
