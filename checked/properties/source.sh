#!/bin/sh
# usage: source.sh DIR MODULE ; puts the module of properties, all programs,
# and what both import into DIR/source (new), and prints the path of the module
# there. They have to be in one folder, since GHC puts its dumps beside a source
# that it finds through a path of -i. tree.sh has the Core of the module printed
# there, and so does prove.sh, once more.
here=$(cd "$(dirname "$0")" && pwd); rm -rf "$1/source"; mkdir "$1/source"; cp "$here"/../programs/*.hs "$here"/Say.hs "$here"/Said.hs "$here/$2.hs" "$1/source/" || exit 1
kinds=$("$here/kinds.sh" "$2"); [ -z "$kinds" ] || cp "$kinds" "$1/source/$2.kinds" || exit 1; echo "$1/source/$2.hs"
