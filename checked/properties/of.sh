#!/bin/sh
# usage: checked/properties/of.sh M ; prints the program that the properties
# of checked/properties/MProps.hs are about, a module of checked/programs/: M,
# unless this list has another one
sed -n "s/^$1 //p" <<L | grep . || echo "$1"
Bezout Gcd
Trips Puzzle
Rook Move
L
