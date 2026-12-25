#!/bin/sh
# usage: checked/properties/wanted.sh MODULE ; prints the properties of
# checked/properties/MODULE.hs that its tree has to prove: those without a line
# `-- not proved: REASON` or `-- refuted` above them.
awk '/^-- (not proved: |refuted)/ {skip = 1; next} /^p_[^ ]* ::/ {if (!skip) print $1} !/^--/ {skip = 0}' "$(dirname "$0")/$1.hs"
