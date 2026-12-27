#!/bin/sh
# usage: checked/inputs.sh TREE..
#
# Checks that `make.sh inputs trees` names every file that a tree is made
# from. It builds trees of MADE again, in a kit that has only the files on that
# list, and compares their modules with those of MADE. A script or a hand file
# that is missing from the list is missing in that kit, so the tree is not made
# or differs. In the real kit a change of such a file would not rebuild the
# trees.
#
# A tree of properties needs the tree of its program among the TREEs, whose hand
# files it uses by the line in proofs.list.
[ $# != 0 ] || { sed -n 2,12p "$0"; exit 2; }
kit=$(cd "$(dirname "$0")/.." && pwd); export MADE=$(cd "${MADE:-$kit/made}" && pwd); c=$MADE/tmp/inputs; bad=0; rm -rf "$c"; mkdir -p "$c/kit/checked" "$c/made/trees" "$c/made/stamps"; cd "$kit" || exit 2
export GHC_TREE=$(realpath "${GHC_TREE:-$kit/../ghc}") RATTLE_TREE=$(realpath "${RATTLE_TREE:-$kit/../rattle}") ANTT=$(realpath "${ANTT:-$kit/antt-target/release/antt}")
./make.sh inputs trees | grep -v '^/' | cpio -pdm --quiet "$c/kit" || exit 1; cp make.sh "$c/kit/"; cp checked/nofib.sh "$c/kit/checked/"; for d; do grep "^$d " checked/proofs.list; done > "$c/kit/checked/proofs.list"
for x in library primitives.core plugin tools; do ln -s "$MADE/$x" "$c/made/$x"; done; cp "$MADE"/stamps/* "$c/made/stamps/"; rm -f "$c/made/stamps/trees"
# these few trees do not use all of library/
(cd "$c/kit" && MADE=$c/made ./make.sh trees) > "$c/said" 2>&1 || grep -q '^STOP: no tree of' "$c/said" || { tail -5 "$c/said"; bad=1; }
# without the files that prove.sh writes
modules() { (cd "$1/antt/src" && for f in *.antt; do case $f in Lib.antt | Said* | Case[!a-z]*) ;; *) sha256sum "$f";; esac; done); }
for d; do
  if [ ! -f "$c/made/trees/$d/finished" ]; then echo "$d: not made"; bad=1; continue; fi
  modules "$c/made/trees/$d" > "$c/new"; other=$(modules "$MADE/trees/$d" | diff - "$c/new" | sed -n 's/^[<>] [^ ]* *//p' | sort -u)
  if [ "$other" ]; then echo "$d: otherwise than in MADE:" $other; bad=1; else echo "$d: $(wc -l < "$c/new") modules, the same"; fi; done
exit $bad
