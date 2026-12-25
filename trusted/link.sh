#!/bin/sh
# Joins what the printer wrote for a program and for GHC's library modules into
# DIR/antt/src/Program.antt: a type of names, and the program.
#
# usage: link.sh [OPTION...] DIR MODULE NAME...
#
# A NAME is one of MODULE, or it is OTHER:NAME for another module, of the
# program or of a library.
#
# The Core of the program is in DIR/build/*.core, and that of the libraries
# in MADE/library/*.core (print.sh). MADE is what make.sh makes, by default
# ../made.
#
# The mark of a name says its module: z`count is in MODULE, Base`map in
# GHC.Internal.Base, and Prim`+# is a primitive operation. Link.hs determines
# which definition a name means, and which names stop the linker. If there
# are such names, it prints each of them and who calls it, and exits with
# 1. DIR/build/linked.json has the same for other scripts.
#
#   --all    writes linked.json after errors too, for what was reached
#   --quiet
#   --kit    adds `foldr`, which the files of checked/tree name
here=$(cd "$(dirname "$0")" && pwd); made=${MADE:-$here/../made}; exec "$here/../checked/on" "$made/tools/link" "$here" "$made" "$@"
