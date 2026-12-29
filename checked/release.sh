#!/bin/sh
# usage: checked/release.sh INSTALLED REVISION TREE
#
# Makes TREE (new) from a release of GHC, for use by make.sh in place of a
# source tree of GHC. The release is installed with its libraries in the folder
# INSTALLED, and the sources are those of the REVISION in GHC_REPO, by default
# ../ghc, which is only read. It stops if the compiler names another commit than
# REVISION: theorems over such a tree would be about a library that this GHC
# does not have.
#
# TREE gets the sources that the kit needs; under _build/stage1 a link to the
# compiler, one to its package database, and the .hi files of the libraries;
# and the .hs files that hsc2hs makes. TREE/revision says what it was made
# from. Then run GHC_TREE=TREE MADE=FOLDER ./make.sh
[ $# = 3 ] || { sed -n 2,14p "$0"; exit 2; }
kit=$(cd "$(dirname "$0")/.." && pwd); from=$(cd "$1" && pwd) || exit 1; ghc=$from/bin/ghc; r=$2; repo=$(realpath "${GHC_REPO:-$kit/../ghc}")
[ ! -e "$3" ] || { echo "$3 exists already; to make it again, delete it first"; exit 1; }; g() { git --no-optional-locks -C "$repo" "$@"; }
c=$(g rev-parse --verify "$r^{commit}") || exit 1; of=$("$ghc" --info | sed -n 's/.*"Project Git commit id","\([^"]*\)".*/\1/p')
[ "$of" = "$c" ] || { echo "STOP: $ghc was built from the commit ${of:-that it does not name}, and the sources of $r are those of $c"; exit 1; }; mkdir -p "$3"; t=$(cd "$3" && pwd)
files=$(g ls-tree -r --name-only "$r" compiler/GHC/Builtin compiler/GHC/Types/Id/Make.hs compiler/GHC/Core/Opt/ConstantFold.hs compiler/GHC/StgToCmm/Prim.hs libraries/ghc-internal libraries/ghc-prim libraries/ghc-bignum)
g archive "$r" $files | tar x -C "$t" || exit 1
# the libraries that are in separate repositories, at the revision that GHC's
# tree names; of `containers` only the folder of this name, without its tests
for p in transformers:. containers:containers; do
  sub=$(g rev-parse "$r:libraries/${p%:*}") || exit 1; mkdir -p "$t/libraries/${p%:*}"
  git --no-optional-locks -C "$repo/libraries/${p%:*}" archive -o "$t/libraries/source.tar" "$sub" "${p#*:}" && tar xf "$t/libraries/source.tar" -C "$t/libraries/${p%:*}" && rm "$t/libraries/source.tar" || exit 1
done
b=$t/_build/stage1; mkdir -p "$b/bin" "$b/lib"; ln -s "$from/bin/ghc" "$b/bin/ghc"; lib=$("$ghc" --print-libdir); ln -s "$(dirname "$lib")/bin/unlit" "$b/bin/unlit"; ln -s "$lib/package.conf.d" "$b/lib/package.conf.d"
for p in ghc-internal ghc-prim ghc-bignum transformers containers/containers; do
  # an empty package that only re-exports another
  d=$(ls -d "$lib"/*/"${p#*/}"-[0-9]*/ | head -1); [ -z "$(find "$d" -name '*.hi' ! -name Dummy.hi | head -1)" ] && continue
  o=$b/libraries/$p/build; mkdir -p "$o/autogen"; (cd "$d" && find . -name '*.hi' | cpio -pdm --quiet "$o") || exit 1; [ -d "$d/include" ] && cp -r "$d/include" "$o/include"
  # GHC defines the MIN_VERSION macros for the packages that it is told to use
  : > "$o/autogen/cabal_macros.h"
  (cd "$t" && find "libraries/$p" -name '*.hsc') | while read -r f; do
    # not for this platform
    m=${f#libraries/"$p"/src/}; m=${m%.hsc}; [ -f "$o/$m.hi" ] || continue
    mkdir -p "$(dirname "$o/$m")"; (cd "$t" && "$kit"/checked/on "$from/bin/hsc2hs" -I"$(echo "$lib"/*/rts-*/include)" -I"libraries/$p/include" -I"$o/include" -o "$o/$m.hs" "$f") > "$o/hsc.log" 2>&1 || echo "$f: hsc2hs fails: $(grep -m1 error: "$o/hsc.log")"
  done
done
# with the checksum of this script, from which ci/run.sh and the stamps of
# make.sh detect that it has changed
{ echo "$r $c, a release put together by release.sh $(cksum < "$kit/checked/release.sh" | cut -d' ' -f1)"; "$ghc" --info | grep 'Project Git commit id'; } > "$t/revision"; cat "$t/revision"
