#!/bin/sh
# usage: checked/properties/harness.sh O GHC DB IDS FOLDER..
#
# Puts compiled modules into the folder O, where GHC looks for the results
# of earlier runs, so that it does not compile them for each version of each
# program. They are Say.hs and the modules of harness/ that test programs of
# properties import.
#
# test.sh and others.sh run this script. IDS are their options for the packages
# that come with GHC, and a FOLDER is one that GHC searches before harness/. If
# a FOLDER has a module of one of these names, such as a harness with a planted
# fault, nothing is put into O.
#
# The compiled modules are kept in MADE/harness, once for each version of these
# modules, GHC, IDS and package database DB. GHC compares the files in O with
# the sources and with its options, and compiles again, only in O, what is
# missing or does not fit. So only time and disk space depend on this script,
# and it ends without an error.
#
# These programs share GHC's libraries and QuickCheck, else each would have its
# own copy of them, 4 MB. For that GHC only accepts compiled modules that were
# made with `-dynamic` too, as here.
#
# If a library has moved since a program was linked, GHC links the program
# again, since it has recorded the libraries that a splice loaded. So this
# script is not for a program without a splice.
here=$(cd "$(dirname "$0")" && pwd); o=$1 ghc=$2 db=$3 ids=$4; shift 4; ms="Say Said Some Check Others"
for d; do for m in $ms; do [ ! -e "$d/$m.hs" ] || exit 0; done; done
made=${MADE:-$here/../../made}/harness; r=$made/$({ cat "$0" "$here"/harness/*.hs "$here/Say.hs"; "$ghc" --info; echo "$db $ids"; cat "$db"/QuickCheck-*.conf; } | sha256sum | cut -c1-16)
# made in a temporary folder and renamed, since several tests may start at once;
# the first one is kept
if [ ! -d "$r" ]; then
  # those of older sources, and what a killed run left
  mkdir -p "$made"; find "$made" -mindepth 1 -maxdepth 1 -mmin +1440 -exec rm -rf {} +
  n=$(mktemp -d "$made/new.XXXXXX") || exit 0
  "$here/../on" "$ghc" -XGHC2024 -package-env - -XMultiWayIf -package-db "$db" -package QuickCheck $ids -package template-haskell -package unix -O0 -w -v0 -dynamic \
    -i"$here/harness:$here" -odir "$n" -hidir "$n" -dumpdir "$n" -no-link "$here/harness/Check.hs" "$here/harness/Others.hs" > /dev/null 2>&1 && chmod 755 "$n" && mv -T "$n" "$r" 2> /dev/null || rm -rf "$n"
fi
# When GHC compiles one again, it writes into the existing .hi, but replaces
# the old .o by a new file. So the .hi is a copy; it keeps its time, since GHC
# ignores an .o that is older.
rm -f "$o"/*.dyn_*  # an older kit left them
for m in $ms; do cp -fp "$r/$m.hi" "$o/"; ln -f "$r/$m.o" "$o/" || cp -fp "$r/$m.o" "$o/"; done 2> /dev/null; exit 0
