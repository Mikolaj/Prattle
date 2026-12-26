#!/bin/sh
# usage: print.sh FOLDER MODULE... ; prints the Core of modules of GHC's
# libraries to FOLDER/MODULE.core. Each module is compiled separately with the
# plugin, as many at a time as checked/on has CPUs. The messages are in the
# order of the MODULEs.
#
# The unit of a module is found by the place of its source: see `units`
# below. MADE is the folder of what make.sh makes.
#
# The two -f flags give data constructors the fields that they have in the .hi
# files, which were built with -O.
#
# The .hi files are copies of those that GHC's build left. Those of .hs-boot
# files, which a release does not have, are made here. Nothing under GHC_TREE is
# written.
here=$(cd "$(dirname "$0")" && pwd); export GHC_TREE=$(realpath "${GHC_TREE:-$here/../../ghc}") MADE=$(cd "${MADE:-$here/../made}" && pwd); [ "$GHC_TREE" ] && [ "$MADE" ] || exit 2; g=$GHC_TREE; made=$MADE; L=$g/libraries; B=$g/_build/stage1
[ "$1" = -1 ] && { one=1; shift; }
# GHC finds the folders of a package relative to the place of the package
# database, so `db` is its real path
mkdir -p "$1"; o=$(cd "$1" && pwd) || exit 2; shift; so=$made/plugin/print-core.so; ghc=$B/bin/ghc; db=$(realpath "$B/lib/package.conf.d")
units="ghc-internal:src ghc-prim:. ghc-bignum:src transformers:. containers/containers:src base:src array:."
find_unit() { # MODULE: sets unit, src, dir, ext, f
  unit=
  for u in $units; do
    d=${u%%:*}; s=$L/$d/${u#*:}; f=$(echo "$1" | tr . /)
    # the inverse of the renaming that PrintNames.hs does for the modules of
    # these two
    case $d in ghc-prim) f=GHC/${f#GHC/Internal/};; ghc-bignum) f=GHC/Num/${f#GHC/Internal/Bignum/};; esac
    for e in hs hsc; do [ -f "$s/$f.$e" ] && { unit=$(basename "$d"); src=$s; dir=$d; ext=$e; return 0; }; done
  done
  return 1
}
settings() { # for the unit ; sets b, hi, id, flags
  b=$B/libraries/$dir/build; hi=$made/hi/$unit; conf=$(ls "$db/$unit"-[0-9]*.conf 2>/dev/null | head -1); id=$(basename "$conf" .conf)
  # the language is the one in the cabal file of the library
  lang=$(cat "$L/$dir"/*.cabal "$L/$dir"/*.cabal.in 2>/dev/null | grep -im1 'default-language:' | sed 's/.*: *//')
  # only the packages that come with GHC
  flags="-package-env - -clear-package-db -global-package-db -X$lang"
  [ $unit = ghc-internal ] && flags="$flags -XNoImplicitPrelude $("$ghc" --show-options | grep -x -e -frebindable-known-names)"
  # GHC uses the plain names of these units
  case $unit in ghc-internal | ghc-prim | ghc-bignum)
    id=$unit; flags="$flags -hide-all-packages -no-global-package-db -package-db $db"
    for p in $(sed -n '/^depends:/,/^[^ d]/p' "$conf" | grep '^depends:\|^ ' | sed 's/^depends://'); do flags="$flags -package-id $p"; done
  esac
}
compile() { # FROM OUT-hi OUT-o FILE FLAG...
  (cd "$1" && shift && h=$1 && k=$2 && file=$3 && shift 3 && "$here"/../checked/on "$ghc" -O0 -fno-omit-interface-pragmas -funbox-small-strict-fields -w -this-unit-id $id $flags -i"$src" -i"$b" -hidir "$hi" -odir "$made/work/o/$unit" -stubdir "$made/work/o/$unit" -ohi "$h" -o "$k" \
    -I"$b/include" -I"$L/$dir/include" -I"$b/autogen" -optP-include -optP"$b/autogen/cabal_macros.h" "$@" -fforce-recomp -c "$file")
}
if [ "$one" ]; then
  m=$1; find_unit "$m" || { echo "$m: no source"; exit 1; }
  # GHC puts the path into the text of a call stack, so it is the same path
  # wherever GHC's tree is
  settings; mkdir -p "$made/work/o/$unit"; if [ $ext = hsc ]; then from=$b; [ -f "$b/$f.hs" ] || { echo "$m: .hsc, not built"; exit 1; }; else from=$src; fi
  [ -f "$hi/$f.hi-boot" ] && cp "$hi/$f.hi-boot" "$made/work/o/$m.hi-boot"
  # a file of an earlier run would be mistaken for one of this run, if the
  # plugin writes under another name
  rm -f "$o/$m.core"
  compile "$from" "$made/work/o/$m.hi" "$made/work/o/$m.o" "$f.hs" "-fplugin-library=$so;print-core;PrintCore;[\"$o\"]" > "$o/$m.log" 2>&1 && { [ -f "$o/$m.core" ] || ! echo "it is printed under another name" >> "$o/$m.log"; } && exit
  echo "$m failed: $(grep -v '^$' "$o/$m.log" | head -4 | cut -c1-220 | tr '\n' ' ')"; rm -f "$o/$m.core"; exit 1
fi
for m in "$@"; do
  find_unit "$m" && [ ! -d "$made/hi/$unit" ] || continue
  settings; mkdir -p "$hi" "$made/work/o/$unit"; (cd "$b" && find . -name '*.hi' -o -name '*.hi-boot' | cpio -pdm --quiet "$hi")
  boots=$(cd "$src" && [ -z "$(cd "$b" && find . -name '*.hi-boot' | head -1)" ] && find . -name '*.hs-boot' | sed 's@^\./@@' | LC_ALL=C sort)
  # one may need another one, so this is repeated as long as some succeed
  while [ "$boots" ]; do
    left=; for f in $boots; do compile "$src" "$hi/${f%.hs-boot}.hi-boot" "$made/work/o/boot.o-boot" "$f" > "$made/work/o/boot.log" 2>&1 || { left="$left $f"; cp "$made/work/o/boot.log" "$made/work/o/$(basename "$f").log"; }; done
    [ "$(echo $left)" = "$(echo $boots)" ] && { echo "$unit: not compiled:$left"; break; }; boots=$left
  done
done
mkdir -p "$made/work"; work=$(mktemp -d "$made/work/said.XXXXXX")
printf '%s\n' "$@" | xargs -P "$("$here"/../checked/on nproc)" -I@ sh -c '"$1" -1 "$2" "$3" > "$4/$3" 2>&1' - "$here/print.sh" "$o" @ "$work"; bad=$?
for m in "$@"; do cat "$work/$m"; done; rm -rf "$work"; [ $bad = 0 ]
