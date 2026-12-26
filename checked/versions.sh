#!/bin/sh
# usage: checked/versions.sh ; compiles a program that uses `nubOrd` of
# `containers`, while GHC is offered another version of this package than the
# one that comes with it.
#
# The other version is containers-9, which this script makes in a package
# database under MADE. Its `nubOrd` has no `Ord` in its type and returns no
# elements. It must not be used when it is offered by GHC_PACKAGE_PATH, or as
# the user's database in a HOME that is made here. Where FLAGS forces it on GHC,
# the linker has to stop at its name.
kit=$(cd "$(dirname "$0")" && pwd); export MADE="$(cd "${MADE:-$kit/../made}" && pwd)" GHC_TREE="$(realpath "${GHC_TREE:-$kit/../../ghc}")"; d=$MADE/tmp/versions
ghc=$GHC_TREE/_build/stage1/bin/ghc; pkg=$(dirname "$(readlink -f "$ghc")")/ghc-pkg; rm -rf "$d"; mkdir -p "$d/nine/Data/Containers"; unset GHC_PACKAGE_PATH FLAGS; taken=0
stop() { echo "STOP: $1"; exit 1; }
printf 'module Data.Containers.ListUtils where\n\nnubOrd :: [a] -> [a]\nnubOrd _ = []\n' > "$d/nine/Data/Containers/ListUtils.hs"
printf 'module Uses where\n\nimport Data.Containers.ListUtils (nubOrd)\n\nonce :: [Int] -> [Int]\nonce = nubOrd\n' > "$d/Uses.hs"
printf 'name: containers\nversion: 9\nid: containers-9\nkey: containers-9\nexposed: True\nexposed-modules: Data.Containers.ListUtils\nimport-dirs: %s\n' "$d/nine" > "$d/nine.conf"
(cd "$d/nine" && "$kit/on" "$ghc" -XGHC2024 -package-env - -clear-package-db -global-package-db -O0 -w -v0 -this-unit-id containers-9 -outputdir . -c Data/Containers/ListUtils.hs) &&
  "$pkg" init "$d/db" && "$pkg" -v0 --package-db="$d/db" register "$d/nine.conf" || stop "containers-9 is not made"
user=$d/user/.ghc/$(uname -m)-linux-$("$ghc" --numeric-version); mkdir -p "$user" && cp -rp "$d/db" "$user/package.conf.d" || stop "there is no database of a user"
used() { grep '^`once = ' "$d/$1/build/Uses.core"; }
other() { echo "TAKEN by $1: $(used "$1")$2"; taken=$((taken + 1)); }
# NAME, and NAME=VALUE for the environment. The `nubOrd` that comes with GHC has
# the instance of `Ord` as an argument
offered() {
  env "$2" "$kit/core.sh" "$d/$1" "$d/Uses.hs" || stop "GHC does not compile Uses.hs"
  used "$1" | grep '^`once = (app `Data\.Containers\.ListUtils:nubOrd ' > /dev/null || other "$1"
}
offered GHC_PACKAGE_PATH "GHC_PACKAGE_PATH=$d/db:"
offered HOME "HOME=$d/user"
FLAGS="-package-db $d/db" "$kit/core.sh" "$d/FLAGS" "$d/Uses.hs" || stop "GHC does not compile Uses.hs"
! "$kit/../trusted/link.sh" --quiet "$d/FLAGS" Uses once > "$d/said" 2>&1 && grep 'ListUtils@containers-9 is not printed' "$d/said" > /dev/null || other FLAGS "; the linker: $(head -1 "$d/said")"
echo "3 ways to another containers, $taken taken"; [ $taken = 0 ]
