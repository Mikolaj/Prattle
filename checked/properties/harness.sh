#!/bin/sh
# usage: checked/properties/harness.sh O GHC DB IDS FOLDER..
#
# Puts the compiled modules of harness/ that test programs of properties import,
# and Say.hs, into the folder O, where GHC looks for the results of earlier
# runs. So GHC does not compile them for each version of each program. test.sh
# and others.sh call this script. IDS are their options for the packages that
# come with GHC, and a FOLDER is one that GHC searches before harness/. If it
# has a module with one of these names, such as a harness with a planted fault,
# nothing is put into O.
#
# The compiled modules are in MADE/harness, separately for each version of the
# sources of these modules, GHC, IDS and package database DB. GHC compares what
# it finds in O with the sources and with its options, and what is missing or
# does not match it compiles again, only in O. So only time and disk space
# depend on this script, and it never ends with an error.
here=$(cd "$(dirname "$0")" && pwd); o=$1 ghc=$2 db=$3 ids=$4; shift 4; ms="Say Said Some Check Others"
for d; do for m in $ms; do [ ! -e "$d/$m.hs" ] || exit 0; done; done
made=${MADE:-$here/../../made}/harness; r=$made/$({ cat "$0" "$here"/harness/*.hs "$here/Say.hs"; "$ghc" --info; echo "$db $ids"; cat "$db"/QuickCheck-*.conf; } | sha256sum | cut -c1-16)
# made in a temporary folder and renamed, since several tests may start at once;
# the first one is kept
if [ ! -d "$r" ]; then
  # those of older sources, and what a killed run left
  mkdir -p "$made"; find "$made" -mindepth 1 -maxdepth 1 -mmin +1440 -exec rm -rf {} +
  n=$(mktemp -d "$made/new.XXXXXX") || exit 0
  "$here/../on" "$ghc" -XGHC2024 -package-env - -XMultiWayIf -package-db "$db" -package QuickCheck $ids -package template-haskell -package unix -O0 -w -v0 -dynamic-too \
    -i"$here/harness:$here" -odir "$n" -hidir "$n" -dumpdir "$n" -no-link "$here/harness/Check.hs" "$here/harness/Others.hs" > /dev/null 2>&1 && chmod 755 "$n" && mv -T "$n" "$r" 2> /dev/null || rm -rf "$n"
fi
# When GHC compiles one again, it writes into the existing .hi, but replaces
# the old .o by a new file. So the .hi is a copy; it keeps its time, since GHC
# ignores an .o that is older.
for m in $ms; do for x in hi dyn_hi; do cp -fp "$r/$m.$x" "$o/"; done; for x in o dyn_o; do ln -f "$r/$m.$x" "$o/" || cp -fp "$r/$m.$x" "$o/"; done; done 2> /dev/null; exit 0
