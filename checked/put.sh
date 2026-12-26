#!/bin/sh
# usage: checked/put.sh DIR HANDS
#
# Makes the Eq files of DIR, a project of start.sh, again from the folder HANDS,
# callees first. For each file NAME.antt there with the first line `-- by
# hand: NAME [turns] [rounds] [partial] [chars] [open] [unbounded]` it makes a
# new print, puts this text in, and has its clauses computed. Any other file is
# a module and is copied. This needs MADE/tools/hand.
#
# If a function that is needed, or a loop that a text reaches, has no file
# there and none in library/, writes.py tries to write one, which is then in
# DIR/written, and the script says so. This is not done with WRITES=no.
#
# The script stops if there is no place for the handwritten text, if two
# functions, or a function and a handwritten module, would have the same Eq
# file, or if AnTT refuses the file or reaches a limit. DIR/out/EqNAME.print is
# the print, and DIR/out/EqNAME.put has the messages.
#
# A module that was changed after this script made it is made again too: the
# script says so, and keeps the changed one as DIR/out/NAME.yours.
[ $# = 2 ] || { sed -n 2,20p "$0"; exit 2; }
kit=$(cd "$(dirname "$0")" && pwd); dir=$(cd "$1" && pwd); hands=$(cd "$2" && pwd) || { echo "STOP: there is no folder $2"; exit 1; }; made=$(cd "${MADE:-$kit/../made}" && pwd); src=$dir/antt/src
# an empty folder is allowed: then the tool writes what it can
[ -e "$(set -- "$hands"/*.antt; echo "$1")" ] && files=1 || files=
# a handwritten module would replace a file of the same name
for f in "$hands"/*.antt; do
  b=${f##*/}; if [ -e "$kit/../trusted/$b" ] || [ -e "$kit/tree/$b" ] || [ "$b" = Program.antt ] || [ "$b" = Own.antt ] || [ "$b" = Lib.antt ] || [ "$b" != "${b#Said}" ] || [ "$b" != "${b#Case}" ]; then echo "STOP: $f has the name of a file of the kit"; exit 1; fi; done
# put.sh was run by hand on a tree of make.sh: make.sh will make the tree again,
# whatever the result here
[ ! -f "$dir/finished" ] || rm -f "$made/stamps/trees" "$dir/finished"
"$kit/from.sh" keep "$dir" || exit 1
rm -f "$dir/partial" "$dir/from.hands"; [ "$hands" = "$dir/written" ] || rm -rf "$dir/written"; [ ! -f "$dir/modules" ] || (cd "$src" && xargs rm -f < "$dir/modules")
# before a hand file is read: if one changes after this, it differs from the
# list
"$kit/from.sh" "$dir" "$hands" > "$dir/from.hands.new"
# also if it stops, since then the last file is often edited by hand
trap '"$kit/from.sh" "$dir" modules > "$dir/modules.sums"' EXIT
[ ! $files ] || for f in "$hands"/*.antt; do head -1 "$f" | grep -q '^-- by \(hand\|tool\): ' || { cp "$f" "$src/"; basename "$f"; }; done > "$dir/modules"
(cd "$kit" && python3 -c 'import sys, codes; codes.library_file(sys.argv[1])' "$dir")
python3 "$kit/skeleton.py" "$dir" order ${files:+"$hands"/*.antt} > "$dir/order" || { cat "$dir/order"; exit 1; }
limit() { echo "STOP: $1: AnTT gave no answer about $m, which is no refusal: a limit was met, of memory, which MEMORY raises, or of time, which SLOW raises:"; tail -4 "$dir/out/$m.put" | cut -c1-600; exit 1; }
while read -r f name how; do
  rm -f "$src/$(python3 "$kit/skeleton.py" "$dir" module "$name").antt"
  # there is no hand file: the tool makes one from the Core
  if [ "$f" = + ]; then
    said=$(python3 "$kit/writes.py" "$dir" "$name" $how 2>&1); code=$?; [ $code = 0 ] || [ $code = 1 ] || { echo "$said" | tail -5; exit 1; }
    if [ $code = 0 ]; then echo "$(python3 "$kit/skeleton.py" "$dir" module "$name").antt" >> "$dir/modules"; echo "note: the tool wrote the file of $(echo "$said" | head -1): its plain function says what the Core does and not what it should do"
    else echo "note: no file for $name, so no entry; the tool tried: $(echo "$said" | sed "s/^[^ ]*: //" | cut -c1-300 | tr '\n' ';')"; fi
    continue
  fi
  # a dictionary: its clause is its value, and there is no hand file
  if [ "$f" = - ]; then
    out=$(python3 "$kit/skeleton.py" "$dir" "$name" $how 2>&1); code=$?; m=$(python3 "$kit/skeleton.py" "$dir" module "$name"); echo "$m.antt" >> "$dir/modules"; echo "$out" > "$dir/out/$m.put"; grep "^$m: exit\|^note: the instance" "$dir/out/$m.put"
    # the step limit says something about the clause, the memory limit only
    # about the computer
    case $code in 3 | 124) grep -q 'at the step limit' "$dir/out/$m.put" || limit "$name";; esac
    # If the clause of a dictionary has no value, callers enter its Core. For a
    # method that calls itself or throws, write a hand file, `INSTANCE.METHOD`.
    [ $code = 0 ] && ! grep -q 'holes: ?' "$dir/out/$m.put" || { rm -f "$src/$m.antt"; echo "note: the clause of the dictionary $name gives no value, so it has no entry; see out/$m.put"; }
    continue
  fi
  out=$(python3 "$kit/skeleton.py" "$dir" "$name" $how hand "$f" 2>&1) || { echo "$out"; exit 1; }
  file=$(echo "$out" | tail -1); m=$(basename "$file" .antt); echo "$m.antt" >> "$dir/modules"; echo "$out" > "$dir/out/$m.put"
  grep -q '^-- ---- a function that is passed on' "$file" && python3 "$kit/clause.py" "$dir" "$m" >> "$dir/out/$m.put" 2>&1
  mv "$file" "$dir/out/$m.print"
  "$kit/on" "$made/tools/hand" put "$f" "$dir/out/$m.print" "$file" || { grep '^abbrev pub .*_text :' "$dir/out/$m.print" | sed 's/^abbrev pub \(.*\)_text .*/  there is: \1/'; exit 1; }
  python3 "$kit/clause.py" "$dir" "$m" again >> "$dir/out/$m.put" 2>&1; code=$?
  grep '^note: ' "$dir/out/$m.put"; tail -1 "$dir/out/$m.put"
  case $code in 3 | 124) limit "$f";; esac
  [ $code = 0 ] || { [ ! -e "$(set -- "$dir"/written/*.antt; echo "$1")" ] || echo "note: some callees have a file that the tool wrote; without these, with WRITES=no, the clause may be different"; echo "STOP: $f: AnTT refuses $m:"; grep ': [A-Z][A-Za-z]*:' "$dir/out/$m.put" | cut -c1-600 | head -5 | grep . || { echo "  AnTT gave no message with a location; the end of out/$m.put:"; tail -5 "$dir/out/$m.put" | cut -c1-600; }; exit 1; }
done < "$dir/order"
mv "$dir/from.hands.new" "$dir/from.hands"
