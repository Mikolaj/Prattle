#!/bin/sh
# usage: checked/order.sh [EXAMPLE..]
#
# Checks for each example of checked/order.list, or of LIST, whether the wish
# and the properties were there before the code, and prints for each property
# whether the code was in the tree when the property was written or changed. It
# uses git's history up to REV, by default HEAD. It ends with an error if an
# example is not in the order that the list claims for it.
#
# With names it shows the commits. Git records when something was committed, not
# when it was written or by whom. REPO is a folder of the repository, by default
# the kit.
kit=$(cd "$(dirname "$0")/.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd) || exit 2; export LIST="${LIST:-$kit/checked/order.list}" REV="${REV:-HEAD}" LC_ALL=C.UTF-8; out=$made/order; mkdir -p "$out"
[ "$out/order" -nt "$kit/checked/History.hs" ] || "$kit/checked/on" "${GHC_TREE:-$kit/../ghc}/_build/stage1/bin/ghc" -XGHC2024 -package-env - -clear-package-db -global-package-db -Wall -O0 -v0 -outputdir "$out/o" -o "$out/order" "$kit/checked/History.hs" || exit 2
cd "${REPO:-$kit}" && PREFIX=$(git rev-parse --show-prefix 2> /dev/null) && export PREFIX ||
  { echo "CONDITIONAL: if the spec came first, which cannot be checked, since $PWD has no git history"; echo "0 examples, 0 not in the order that their list claims"; exit 0; }
cd "$(git rev-parse --show-toplevel)" && exec "$kit/checked/on" "$out/order" "$@"
