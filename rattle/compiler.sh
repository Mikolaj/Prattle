#!/bin/bash
# usage: rattle/compiler.sh library ; proves Rattle's library with Rattle's
# compiler and leaves the theorems in RATTLE_LIB. This is needed once, and takes
# about 40 minutes and 7 GiB of memory. What is there and still valid is kept.
#
# prove.sh sources this file for its functions. They call the steps of the
# compiler like Rattle's bazel/proofs.bzl, but without Bazel. A CRATE is one
# of the library, `cli` of Rattle's example zlib, one of ours, which prove.sh
# copies to $W/crates, or `program`. For our crates the kit's tree is one more
# library of the logic, `Deep`.
#
# RATTLE_SOURCE is the folder rattle/ of Rattle's sources in which the compiler
# was built, and RATTLE_BINARY is the compiler.
kit=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd); here=$kit/rattle; export MADE=$(cd "${MADE:-$kit/made}" && pwd) LC_ALL=C
R=$(realpath -m "${RATTLE_SOURCE:-${RATTLE_TREE:-$kit/../rattle}/rattle}") bin=$(realpath -m "${RATTLE_BINARY:-${RATTLE_SOURCE:-$R}/build/rattle}") LIB=$(realpath -m "${RATTLE_LIB:-$MADE/rattle-library}"); ours=
export GLIBC_TUNABLES=glibc.malloc.top_pad=67108864:glibc.malloc.hugetlb=1:glibc.malloc.tcache_count=1000
base="core os access global heap alloc std" stated='compiler_logic|stated_logic|logic'; linux="$stated|linux_logic"; threads=$(echo "${CPUS:-0}" | tr , '\n' | grep -c .)

is_base() { [[ " $base " = *" $1 "* ]]; }
in_library() { is_base "$1" || [ "$1" = cli ]; }
folder() { if is_base "$1"; then echo "$R/library/$1"; elif [ "$1" = cli ]; then echo "$R/examples/zlib/cli"; else echo "$W/crates/$1"; fi; }
out() { if in_library "$1"; then echo "$LIB/$1"; else echo "$W/$1"; fi; }
# CRATE ; prints the crates that it names; each of ours may name those before it
# in its row
direct() {
  case $1 in core) ;; os|global) echo core;; access) echo core os;; heap) echo core access os;; alloc) echo core global;; std) echo core access alloc global heap os;; cli) echo core std;; program) echo core $ours cli std;;
    *) echo core std; for c_ in $ours; do [ "$c_" != "$1" ] || break; echo "$c_"; done;; esac; }
# each crate comes after those that it names
below() { local d; for d in $(direct "$1"); do below "$d"; echo "$d"; done | awk '!seen[$0]++'; }
depth() { case $1 in core) echo 2;; os) echo 1;; access) echo 0;; heap) echo 4;; alloc) echo 6;; std) echo 9;; esac; }
left_out() { case $1 in core) echo any-outline-unproved mem-unproved object-unproved slice-disjoint-unproved;; alloc) echo alloc-unproved object-unproved vec-unproved;;
  # modules that a crate's theorem leaves out, as in its BUILD.bazel
  std) echo error-unproved object-unproved rc-object-counts-unproved string-unproved sync-arc-object-counts-unproved;; esac; }

# the libraries of the logic, `FOLDER NAME` on a line, in the order of
# bazel/BUILD.bazel; with `tree` also the kit's tree
logics() { sed -En '/name = "('"$1"')"/,/^\)/ s|.*"//(.*)": "(.*)",?.*|\1 \2|p' "$R/bazel/BUILD.bazel" |
  sed "s|^antt:std|antt/lib|; s|^antt:native|antt/lib/native|; s|^antt:reals|antt/lib/reals|; s|^antt:text|antt/lib/native-text|; s|^antt:|antt/port/|; s|^logic/linux/table|build/call-table|; s|}.*||; s|^|$R/|"; [ -z "$2" ] || echo "$W/tree Deep"; }
hashes() { logics "$@" | while read -r f n; do bash "$R/bazel/hash_library.sh" "$n" "$f/src" $(find -L "$f/src" -name '*.antt' -printf '%P\n' | sort); done; }
logic_words() { logics "$@" | while read -r f n; do echo --logic "$n=$f/src"; done; }
logic_of() { if in_library "$1"; then echo --logic-hashes "$LIB/logic.hashes" --checked-logic "$LIB/logic" $(logic_words "$stated"); else echo --logic-hashes "$W/logic.hashes" --checked-logic "$W/logic" $(logic_words "$linux" tree); fi; }
specs() { local f d; d=$(folder "$2"); for f in $(cd "$d" && find -L specs lemmas proofs/Impls.antt proofs/Impls -name '*.antt' 2> /dev/null | sort); do
  case $f in specs/*) echo "$1" "${f#specs/}=$d/$f";; lemmas/*) echo "$1" "Lemmas/${f#lemmas/}=$d/$f";; *) echo "$1" "../$f=$d/$f";; esac; done; }
proofs() { local f d; d=$(folder "$1"); for f in $(cd "$d" && find -L proofs -name '*.antt' 2> /dev/null | sort); do echo --antt "${f#proofs/}=$d/$f"; done; }
interfaces() { local d; for d in $(direct "$1"); do echo --interface "$(out "$d").rti"; case $2$1 in all*|heap|alloc|std) echo --codegen-interface "$(out "$d").rtc";; esac; done; }
contracts_of() { local d; for d in $({ for d in $(below "$1"); do ! is_base "$d" || echo "$d"; done; direct "$1" | tr ' ' '\n'; } | awk 'NF && !seen[$0]++'); do echo --contracts "$(out "$d").contracts"; done; }

# Beside each result of a step in RATTLE_LIB there is a file NAME.from with a
# hash of all that it comes from: the compiler and the arguments with which it
# is called, the logic, the text of the crate and of all crates below it, what
# is left out, and for a theorem also its proofs.
declare -A text
files_of() { (cd "$(folder "$1")" && shift && { find -L "$@" -type f 2> /dev/null || true; } | sort | xargs -r sha256sum); }
from() { local d; for d in $(below "$1") "$1"; do [ -n "${text[$d]}" ] || text[$d]=$(files_of "$d" src specs lemmas proofs/Impls.antt proofs/Impls | sha256sum); done
  { sha256sum < "$bin"; sed -n '/^step() {/,/^  esac; }$/p' "$here/compiler.sh"; cat "$LIB/logic.hashes"; for d in $(below "$1") "$1"; do echo "$d ${text[$d]} $(depth "$d") $(left_out "$d")"; done; case $2 in theorem|typing) files_of "$1" proofs;; esac; } | sha256sum; }
fresh() { from "$1" "$2" > /dev/null; [ -e "$LIB/$1.${2/interface/rti}" ] && [ "$(from "$1" "$2")" = "$(cat "$LIB/$1.$2.from" 2> /dev/null)" ]; }   # CRATE STEP

step() { # interface | contracts | theorem | typing | trial CRATE ; verdict PROGRAM
  local s=$1 c=$2 o d mine self= sliced= try=; o=$(out "$c"); ! is_base "$c" || self="--library-crates $c" sliced=--sliced
  local root=$(ls "$(folder "$c")"/src/{lib,main}.rt 2> /dev/null) proving="--crate-name $c --threads $threads $(logic_of "$c")"; [ $s = typing ] || [ -z "$(depth "$c")" ] || proving="$proving --max-type-depth $(depth "$c")"
  rm -rf "${o:?}.${s:?}" "${o:?}.${s:?}.cache"
  case $s in
    interface) rattle interface --crate-name "$c" $self --output "$o.rti" --codegen-output "$o.rtc" $(interfaces "$c" all) "$root";;
    contracts) d=$(for d in $(below "$c") "$c"; do ! is_base "$d" || echo "$d"; done | paste -sd,)
      rattle contracts $proving --library-crates "$d" --output "$o.contracts" $(interfaces "$c") $(contracts_of "$c") $(specs --antt "$c") --untracked "$root";;
    theorem | trial) mine="--contracts $o.contracts"; [ $s$c != theoremprogram ] || mine=$(specs --spec "$c")
      [ $s != trial ] || { try=--trial; mine="$(specs --spec "$c") $(for d in $(below "$c"); do echo --records "$(out "$d").contracts.records"; done)"; }
      rattle theorem $try $proving $self --output "$o.$s" $(interfaces "$c") $(contracts_of "$c") $mine $sliced $(for d in $(left_out "$c"); do echo --unproved-module "$d"; done) $(proofs "$c") --untracked "$root";;
    typing) rattle typing $proving $self --output "$o.typing" $(for d in $(below "$c") "$c"; do echo --contracts "$(out "$d").contracts"; done) $sliced "$o.theorem";;
    verdict) rattle verdict --crate-name program --threads "$threads" $(logic_of program) --output "$o.proved" -O3 $(for d in $(below program); do if is_base "$d"; then echo "$LIB/$d.theorem"; else echo "$(out "$d").typing"; fi; done) "$W/program.theorem";;
  esac; }
# the compiler reserves 9 GiB of addresses. It uses less than 1 for a program,
# and 7 for the theorems of core and std
rattle() { MEMORY=12582912 "$kit/checked/on" -t 6000 "$bin" "$@"; }
# DIR LIBRARIES [tree]
logic() { rattle logic --crate-name checked_logic --threads "$threads" --output "$1" --logic-hashes "$1.hashes" $(logic_words "$2" $3); }

if [ "$0" = "${BASH_SOURCE[0]}" ]; then
  [ "$*" = library ] || { sed -n 2,13p "$0"; exit 2; }; set -e; mkdir -p "$LIB"; W=
  hashes "$stated" > "$LIB/logic.new"; if ! cmp -s "$LIB/logic.new" "$LIB/logic.hashes" || [ ! -d "$LIB/logic" ]; then rm -rf "${LIB:?}/logic"; mv "$LIB/logic.new" "$LIB/logic.hashes"; logic "$LIB/logic" "$stated"; fi; rm -f "${LIB:?}/logic.new"
  hashes "$linux" > "$LIB/linux.hashes"; rm -rf "${LIB:?}/linux"; cp -RL "$LIB/logic" "$LIB/linux"; chmod -R u+w "$LIB/linux"; logic "$LIB/linux" "$linux"
  for s in interface contracts theorem typing; do for c in $base cli; do
    if fresh "$c" $s; then echo "$s $c: as it was"; else echo "$s $c"; x=$(from "$c" $s); rm -f "${LIB:?}/${c:?}.${s:?}.from"; step $s "$c"; echo "$x" > "$LIB/$c.$s.from"; fi; done; done
fi
