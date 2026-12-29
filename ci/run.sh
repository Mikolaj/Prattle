#!/bin/sh
# usage: ci/run.sh TIER ; makes the kit over a release of GHC and runs the tests
# of a tier, on any machine. TIER is smoke, ci or full, as in TESTING.md.
#
# usage: ci/run.sh fetch ; only gets what comes from outside, at the versions
# below: GHC's sources, nofib, Rattle, and AnTT with its second kernel
# antt-core, both of which are built. What is there already is kept. Some
# examples of Liquid Haskell need more, which only the tier full gets, or
# `liquid/make.sh fetch`.
#
# HC and CABAL name a GHC of one of the versions below and a cabal that has an
# index of Hackage. Without them both are installed too. The variable GHC then
# gives the version of GHC, by default 9.14.2.
#
# Everything goes into CI_DIR, by default ci/work, which git ignores. It has
# tools/ with Rattle and AnTT, ghc/ with GHC's sources and interface files and
# with nofib, and made/ from make.sh, where said/ has the output of all tests of
# this run. The tables are in tests/.
#
# The machine needs git, curl, xz, cpio, make, ps, python3 from 3.12, a C
# compiler and the headers of gmp. CPUS and MEMORY are as for the kit; by
# default all CPUs are used.
kit=$(cd "$(dirname "$0")/.." && pwd); cd "$kit" || exit 2; work=${CI_DIR:-$kit/ci/work}; mkdir -p "$work/tools"; work=$(cd "$work" && pwd); T=$work/tools
cabal=3.18.2.0 ghcup=0.2.7.1 ghcup_hash=d083ff040b5113d65189f2ee1e86d71ce6561c12d270cddb225a4d788a79d0cc
# some programs of the kit and thousands of examples come from it; it states no
# license, so it is not in the repository
nofib=d4750745a96ee293612cef0fedd8ed2c9ae8d1a0
# the hash of the nightly that Rattle's rust-toolchain.toml names
rust_hash=d5e592fdea66abb4efb55fbd2dbf3c9c1140a111b5f013d37582cb0a279d0ce3
rattle=$(sed -n 's/^Rattle \([0-9a-f]\{40\}\).*/\1/p' revisions)
[ "${HC:+x}" = "${CABAL:+x}" ] || { echo "STOP: of HC and CABAL only one is given; give both, or none"; exit 1; }
if [ "$HC" ] && [ "$CABAL" ]; then HC=$(command -v "$HC") && ghc=$("$HC" --numeric-version) || { echo "STOP: HC names no GHC"; exit 1; }; else
  ghc=${GHC:-9.14.2} own=$work/own; HC=$own/.ghcup/bin/ghc-$ghc CABAL=$own/.ghcup/bin/cabal-$cabal; export GHCUP_INSTALL_BASE_PREFIX="$own" CABAL_DIR="$own/cabal"; fi
case $ghc in  # the commits of their sources
  9.14.2) from=4639fd4387874d24e236db0ed3ed9e8642455677;;
  9.12.5) from=ff36e1724260496b9689f95ce49d17eebbe821b2;;
  *) echo "STOP: the sources of GHC $ghc are not known here"; exit 1;;
esac
export CPUS="${CPUS:-$(python3 -c 'import os; print(*sorted(os.sched_getaffinity(0)), sep=",")')}" GHC_TREE=$work/ghc RATTLE_TREE=$T/rattle ANTT=$T/antt MADE=$work/made CLONES=$T/clones

step() { echo "== $1, at $(date -u +%T)"; }
download() { # ADDRESS FILE SHA256
  curl -fsSL --retry 5 --retry-delay 10 -o "$2" "$1" && echo "$3  $2" | sha256sum -c --quiet || { rm -f "$2"; echo "STOP: $1 could not be fetched, or has changed"; return 1; }; }
# ADDRESS COMMIT FOLDER [PATH..] ; fetches one commit of a repository, or only
# these paths of it
clone() {
  rm -rf "$3"; git init -q "$3" && git -C "$3" remote add origin "$1" || return 1; d=$3 c=$2; shift 3
  if [ $# != 0 ]; then git -C "$d" config extensions.partialClone origin; git -C "$d" sparse-checkout set --no-cone "$@"; set -- --filter=blob:none; fi
  git -C "$d" fetch -q --depth 1 "$@" origin "$c" && git -C "$d" checkout -q --detach FETCH_HEAD; }
# `command`, since CABAL may be the word `cabal`
cabal() { command $CABAL "$@"; }
# each part is checked separately: the network may have failed between two of
# them
installed() { [ ! "$own" ] || { mkdir -p "$own/.ghcup/bin"; g=$own/.ghcup/bin/ghcup
  { [ -x "$CABAL" ] && [ -x "$HC" ] || { step "GHC $ghc and cabal $cabal"
    download "https://downloads.haskell.org/~ghcup/$ghcup/x86_64-linux-ghcup-$ghcup" "$g" $ghcup_hash && chmod +x "$g" && "$g" install cabal $cabal && "$g" install ghc $ghc; }; } &&
  { [ -f "$CABAL_DIR/packages/hackage.haskell.org/01-index.cache" ] || { step "the index of Hackage"; cabal update; }; }; }; }
gitlab=https://gitlab.haskell.org/ghc
# another compiler of the same version counts as a different one: the tree has
# links to the one that it was made from
sources() { grep -q "^$from .* $(cksum < checked/release.sh | cut -d' ' -f1)\$" "$GHC_TREE/revision" 2> /dev/null && [ "$(readlink -f "$GHC_TREE/_build/stage1/bin/ghc")" = "$(readlink -f "$HC")" ] || { step "the sources of GHC $ghc"; w=$work/sources; rm -rf "$GHC_TREE"
  clone $gitlab/ghc.git $from "$w" /compiler/GHC/Builtin /compiler/GHC/Types/Id /compiler/GHC/Core/Opt /compiler/GHC/StgToCmm /libraries/ghc-internal /libraries/ghc-prim /libraries/ghc-bignum &&
  for p in transformers containers; do clone $gitlab/packages/$p.git "$(git -C "$w" rev-parse HEAD:libraries/$p)" "$w/libraries/$p" || return 1; done &&
  GHC_REPO=$w checked/release.sh "$(dirname "$(dirname "$(readlink -f "$HC")")")" $from "$GHC_TREE" && rm -rf "$w"; }; }
nofib() { [ "$(git -C "$GHC_TREE/nofib" rev-parse HEAD 2> /dev/null)" = $nofib ] || { step "nofib"; clone $gitlab/nofib.git $nofib "$GHC_TREE/nofib"; }; }
rattle() { [ "$(git -C "$T/rattle" rev-parse HEAD 2> /dev/null)" = "$rattle" ] || { step "Rattle $rattle"; clone https://github.com/anthropics/rattle.git "$rattle" "$T/rattle"; }; }
# what is there already is kept
examples() { step "two repositories with examples of Liquid Haskell, which state no license, and the packages that some examples import"; HC=$HC CABAL=$CABAL liquid/make.sh fetch && step "GHC's tests" && ghc-tests/make.sh fetch; }
antt() { [ "$(cat "$T/antt.from" 2> /dev/null)" = "$rattle" ] && [ -x "$ANTT-core" ] || { step "AnTT and its second kernel"; b=$work/build; mkdir -p "$b"
  day=$(sed -n 's/^channel = "nightly-\(.*\)"$/\1/p' "$T/rattle/antt/rust-toolchain.toml"); r=rust-nightly-x86_64-unknown-linux-gnu
  rust=$b/rust-$day; { [ -x "$rust/bin/cargo" ] || { download "https://static.rust-lang.org/dist/$day/$r.tar.xz" "$b/$r.tar.xz" $rust_hash && tar xJf "$b/$r.tar.xz" -C "$b" &&
    "$b/$r/install.sh" --prefix="$rust" --components=rustc,cargo,rust-std-x86_64-unknown-linux-gnu --disable-ldconfig > "$b/rust.log" && rm -rf "${b:?}/$r" "$b/$r.tar.xz"; }; } &&
  (cd "$T/rattle/antt" && PATH="$rust/bin:$PATH" CARGO_HOME=$b/cargo cargo build --locked --release -j "$(echo "$CPUS" | tr , '\n' | wc -l)" -p antt -p antt-core --target-dir "$b/antt") &&
  cp "$b/antt/release/antt" "$b/antt/release/antt-core" "$T/" && echo "$rattle" > "$T/antt.from" && rm -rf "$b"; }; }
fetch() { installed && sources && nofib && rattle && antt || { echo "STOP: not everything could be fetched and built"; return 1; }; }

case $1 in
  fetch) fetch; exit;;
  smoke | ci) fetch || exit 1;;
  full) { fetch && examples; } || exit 1;;
  *) sed -n 2,7p ci/run.sh; exit 2;;
esac
step "the tests of the tier $1"; cabal run -w "$HC" --builddir="$work/dist" prattle-tests -- "$1" --hide-successes; code=$?
step "done, exit $code"; exit $code
