#!/bin/sh
# usage: checked/put.sh DIR HANDS [NAME]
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
# file, if AnTT refuses the file or reaches a limit, or if a script of the kit
# crashes. DIR/out/EqNAME.print is the print, and DIR/out/EqNAME.put has the
# messages.
#
# A module that was changed after this script made it is made again too: the
# script says so, and keeps the changed one as DIR/out/NAME.yours.
#
# With UNTIL=SECONDS in the environment it begins no other function after that
# time, and ends with status 75. The next call with UNTIL and the same DIR and
# HANDS continues there, unless something has changed that the files are made
# from: HANDS, the program, its .kinds, what madeof.sh names, the variables
# WRITES and PLAIN, or a module that is already made. In that case all files are
# made again.
#
# With NAME, a function as in DIR/order, with or without its module, it begins
# there: what the last call made for the functions before it stays, also if that
# call stopped, and NAME and the functions after it are made again. The script
# stops if anything has changed that those before it are made from.
[ $# = 2 ] || [ $# = 3 ] || { sed -n 2,33p "$0"; exit 2; }
kit=$(cd "$(dirname "$0")" && pwd); dir=$(cd "$1" && pwd); hands=$(cd "$2" && pwd) || { echo "STOP: there is no folder $2"; exit 1; }; made=$(cd "${MADE:-$kit/../made}" && pwd); src=$dir/antt/src
# an empty folder is allowed: then the tool writes what it can
[ -e "$(set -- "$hands"/*.antt; echo "$1")" ] && files=1 || files=
# a handwritten module would replace a file of the same name
for f in "$hands"/*.antt; do
  b=${f##*/}; if [ -e "$kit/../trusted/$b" ] || [ -e "$kit/tree/$b" ] || [ "$b" = Program.antt ] || [ "$b" = Own.antt ] || [ "$b" = Lib.antt ] || [ "$b" != "${b#Said}" ] || [ "$b" != "${b#Case}" ]; then echo "STOP: $f has the name of a file of the kit"; exit 1; fi; done
x=$("$kit/from.sh" since "$dir"); [ -z "$x" ] || { echo "STOP: $x; run start.sh again first"; exit 1; }
# put.sh was run by hand on a tree of make.sh: make.sh will make the tree again,
# whatever the result here
[ ! -f "$dir/finished" ] || rm -f "$made/stamps/trees" "$dir/finished"
# before a hand file is read: if one changes after this, it differs from the
# list
began=$(date +%s); "$kit/from.sh" "$dir" "$hands" > "$dir/from.hands.now"
rest=$({ cat "$src/Program.antt" "$dir/kinds"; echo "$WRITES $PLAIN"; cd "$kit/.." && sha256sum $(MADE=$made checked/madeof.sh); } 2> /dev/null | sha256sum); sum=$({ cat "$dir/from.hands.now"; echo "$rest"; } | sha256sum)
sums='"$kit/from.sh" "$dir" modules > "$dir/modules.sums"'
if [ "$UNTIL" ] && [ "$(head -1 "$dir/going" 2> /dev/null)" = "$sum" ] && [ ! "$("$kit/from.sh" compare "$dir/modules.sums" "$dir" modules)" ]; then
  trap "$sums" EXIT; rm "$dir/from.hands.now"; echo "goes on: $(($(wc -l < "$dir/going") - 1)) of $(wc -l < "$dir/order") are done"
elif [ "$3" ]; then
  not() { echo "STOP: $1; a call without a NAME makes everything again"; exit 1; }
  if [ -f "$dir/going" ]; then done=$dir/going was=$dir/from.hands.new; else done=$dir/gone was=$dir/from.hands; fi
  [ -f "$done" ] && [ "$(cat "$dir/rest" 2> /dev/null)" = "$rest" ] || not "no call without a NAME was made here with the current program and kit"
  python3 "$kit/skeleton.py" "$dir" order ${files:+"$hands"/*.antt} > "$dir/order.now" || { cat "$dir/order.now"; exit 1; }
  at=$(NAME=$3 awk '{m = $2; sub(/^[^`]*`/, "", m)} $2 == ENVIRON["NAME"] || m == ENVIRON["NAME"] {print NR " " $2}' "$dir/order.now"); [ "$(echo "$at" | grep -c .)" = 1 ] || not "$3 is not one of the functions of $dir/order.now, each the second word of its line"
  n=$((${at%% *} - 1)) name=${at#* }; early=$(name=$name awk '$1 == "-" && $2 == ENVIRON["name"] {exit} {print}' "$dir/modules")
  [ "$(head -n $n "$dir/order.now")" = "$(head -n $n "$dir/order")" ] && [ "$(head -n $n "$dir/order" | cut -d' ' -f1,2)" = "$(tail -n +2 "$done" | head -n $n)" ] || not "the last call did not reach $name, or the functions before it have changed"
  x=$("$kit/from.sh" compare "$was" "$dir" "$hands" | tr ' ' '\n' | grep -vxF "$(tail -n +$((n + 1)) "$dir/order.now" | cut -d' ' -f1 | sed -n 's@.*/\([^/]*/[^/]*\)$@\1@p')" | paste -sd' ' -); [ ! "$x" ] || not "these texts have changed, and they are not only for $name and the functions after it: $x"
  x=$("$kit/from.sh" compare "$dir/modules.sums" "$dir" modules | tr ' ' '\n' | grep -xF "$early" | paste -sd' ' -); [ ! "$x" ] || not "these files in $src were changed after they were made: $x"
  trap "$sums" EXIT; "$kit/from.sh" keep "$dir" || exit 1
  (cd "$src" && grep '^[^/.-][^/]*\.antt$' "$dir/modules" | grep -vxF "$early" | tr '\n' '\0' | xargs -0r rm -f); echo "$early" > "$dir/modules"
  touch "$dir/partial"; x=$(head -n $n "$dir/order" | cut -d' ' -f2 | grep -xFf "$dir/partial"); rm "$dir/partial"; [ ! "$x" ] || echo "$x" > "$dir/partial"
  mv "$dir/order.now" "$dir/order"; { echo "$sum"; head -n $n "$dir/order" | cut -d' ' -f1,2; } > "$dir/going"; rm -f "$dir/from.hands" "$dir/gone"; mv "$dir/from.hands.now" "$dir/from.hands.new"
  (cd "$kit" && python3 -c 'import sys, codes; codes.library_file(sys.argv[1])' "$dir"); echo "begins with $name and keeps what was made for the $n functions before it"; else
rm -f "$dir/going" "$dir/gone"; "$kit/from.sh" keep "$dir" || exit 1
rm -f "$dir/partial" "$dir/from.hands"; [ "$hands" = "$dir/written" ] || rm -rf "$dir/written"; [ ! -f "$dir/modules" ] || (cd "$src" && grep '^[^/.-][^/]*\.antt$' "$dir/modules" | tr '\n' '\0' | xargs -0r rm -f)
mv "$dir/from.hands.now" "$dir/from.hands.new"
# also if it stops, since then the last file is often edited by hand
trap "$sums" EXIT
[ ! $files ] || for f in "$hands"/*.antt; do head -1 "$f" | grep -q '^-- by \(hand\|tool\): ' || { cp "$f" "$src/"; basename "$f"; }; done > "$dir/modules"
(cd "$kit" && python3 -c 'import sys, codes; codes.library_file(sys.argv[1])' "$dir")
python3 "$kit/skeleton.py" "$dir" order ${files:+"$hands"/*.antt} > "$dir/order" || { cat "$dir/order"; exit 1; }
echo "$sum" > "$dir/going"; echo "$rest" > "$dir/rest"; fi
# checks the output of skeleton.py before it is passed to a command: the name of
# a module, and words
plain() {
  case $1 in '' | [-.]* | */* | *[[:space:]]*) echo "STOP: skeleton.py gives this as the name of a module: $1"; exit 1;; esac; shift
  for w; do case $w in -in=?*) continue;; -arg | -arg*[!0-9]*) ;; -arg* | [!-]*) case $w in *[]*?/[]*) ;; *) continue;; esac;; esac
    # `-in=` has a callee, which may be an operator
    echo "STOP: skeleton.py gives this as a mark of a handwritten file: $w"; exit 1; done; }
limit() { echo "STOP: $1: AnTT gave no answer about $m, which is not a refusal: it reached a limit of memory, which MEMORY raises, or of time, which SLOW raises; if it is the limit of AnTT's steps, neither helps, and a shorter handwritten file is needed:"; tail -4 "$dir/out/$m.put" | cut -c1-600; exit 1; }
# FILE with the output of clause.py
unfinished() { grep '`unfinished` is in the clause: \|: why `unfinished`: ' "$1" | sed 's/^/note: /'; }
# why a clause may not terminate, if its file is not kept
hidden() { grep 'gets no entry\|has a loop and no file\|could not be inferred' "$1" | sed 's/^note: //; s/^/  /' | awk '!said[$0]++' | cut -c1-600; }
from_here() { echo "  after a change of this file, put.sh DIR HANDS '$name' begins with it and keeps what was made for the functions before it"; }
# `$how` is used without quotes below, and `-in=Num`$c*` must not be expanded as
# a pattern for file names
set -f
while read -r f name how; do
  [ -z "$last" ] || echo "$last" >> "$dir/going"; last=; tail -n +2 "$dir/going" | grep -qxF -- "$f $name" && continue; last="$f $name"
  [ -z "$UNTIL" ] || [ $(($(date +%s) - began)) -lt "$UNTIL" ] || { echo "STOP: $UNTIL seconds have passed before $name: the same call continues there"; exit 75; }
  # not a module: the modules that are made for it follow this line
  m=$(python3 "$kit/skeleton.py" "$dir" module "$name"); plain "$m" $how; rm -f "$src/$m.antt"; echo "- $name" >> "$dir/modules"
  # there is no hand file: the tool makes one from the Core
  if [ "$f" = + ]; then
    said=$(python3 "$kit/writes.py" "$dir" "$name" $how 2>&1); code=$?; [ $code = 0 ] || [ $code = 1 ] || { echo "STOP: $name: writes.py ended with $code, which says nothing about the function:"; { echo "$said" | grep 'itself fails' || echo "$said" | tail -5; } | cut -c1-600; exit 1; }
    if [ $code = 0 ]; then echo "$(python3 "$kit/skeleton.py" "$dir" module "$name").antt" >> "$dir/modules"
      case $(echo "$said" | head -1) in *'where the rounds of '*) but=" where those rounds do not end";; *) but=;; esac
      echo "note: the tool wrote the file of $(echo "$said" | head -1): its plain function says what the Core does$but and not what it should do"
    else echo "note: no file for $name, so no entry; the tool tried: $(echo "$said" | sed "s/^[^ ]*: //" | cut -c1-300 | tr '\n' ';')"; [ ! -f "$dir/out/$m.put" ] || hidden "$dir/out/$m.put"; fi
    continue
  fi
  # a dictionary: its clause is its value, and there is no hand file
  if [ "$f" = - ]; then
    out=$(python3 "$kit/skeleton.py" "$dir" "$name" $how 2>&1); code=$?; m=$(python3 "$kit/skeleton.py" "$dir" module "$name"); echo "$m.antt" >> "$dir/modules"; echo "$out" > "$dir/out/$m.put"; grep "^$m: exit\|^note: the instance" "$dir/out/$m.put"
    # the step limit says something about the clause, the memory limit only
    # about the computer
    case $code in 3 | 124) grep -q 'at the step limit' "$dir/out/$m.put" || limit "$name";; esac
    case $code in 0 | 1 | 3 | 124) ! grep -q '^Traceback' "$dir/out/$m.put";; *) false;; esac || { echo "STOP: the dictionary $name: a script ended with $code, which says nothing about it:"; tail -4 "$dir/out/$m.put" | cut -c1-600; exit 1; }
    # If the clause of a dictionary has no value, callers enter its Core. For a
    # method that calls itself or throws, write a hand file, `INSTANCE.METHOD`.
    [ $code = 0 ] && ! grep -q 'holes: ?' "$dir/out/$m.put" || { rm -f "$src/$m.antt"; echo "note: the clause of the dictionary $name gives no value, so it has no entry; see out/$m.put"; hidden "$dir/out/$m.put"; continue; }
    unfinished "$dir/out/$m.put"
    continue
  fi
  out=$(python3 "$kit/skeleton.py" "$dir" "$name" $how hand "$f" 2>&1) || { echo "$out"; exit 1; }
  file=$(echo "$out" | tail -1); m=$(basename "$file" .antt); echo "$m.antt" >> "$dir/modules"; echo "$out" > "$dir/out/$m.put"
  grep -q '^-- ---- a function that is passed on' "$file" && python3 "$kit/clause.py" "$dir" "$m" >> "$dir/out/$m.put" 2>&1
  mv "$file" "$dir/out/$m.print"
  "$kit/on" "$made/tools/hand" put "$f" "$dir/out/$m.print" "$file" || { grep '^abbrev pub .*_text :' "$dir/out/$m.print" | sed 's/^abbrev pub \(.*\)_text .*/  there is: \1/'; from_here; exit 1; }
  python3 "$kit/clause.py" "$dir" "$m" again > "$dir/out/$m.last" 2>&1; code=$?
  # for take.sh, if nothing is written by hand yet; an existing file is from
  # another print, such as one of writes.py
  rm -f "$dir/out/$m.first"; [ "$(grep -c . "$f")" != 1 ] || cp "$file" "$dir/out/$m.first"
  cat "$dir/out/$m.last" >> "$dir/out/$m.put"
  grep '^note: ' "$dir/out/$m.put" | awk '!said[$0]++'; unfinished "$dir/out/$m.last"; tail -1 "$dir/out/$m.put"
  case $code in 3 | 124) limit "$f";; esac
  [ $code = 0 ] || { [ ! -e "$(set +f; set -- "$dir"/written/*.antt; echo "$1")" ] || echo "note: some callees have a file that the tool wrote; without these, with WRITES=no, the clause may be different"; echo "STOP: $f: AnTT refuses $m:"; grep ': [A-Z][A-Za-z]*:' "$dir/out/$m.put" | cut -c1-600 | head -5 | grep . || { echo "  AnTT gave no message with a location; the end of out/$m.put:"; tail -5 "$dir/out/$m.put" | cut -c1-600; }; from_here; exit 1; }
done < "$dir/order"
mv "$dir/going" "$dir/gone"; mv "$dir/from.hands.new" "$dir/from.hands"
