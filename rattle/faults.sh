#!/bin/bash
# usage: rattle/faults.sh PROGRAM [WORD] ; plants the changes that faults.list
# has for the PROGRAM, each in a copy of the kit under WORK, and runs prove.sh
# there. It has to stop at the step and with the words of the list, or, if the
# list says so, not at all.
#
# A stop at another step or for another reason counts as a failure, and so does
# a change that changes nothing. The exit status is 1 if the result of any line
# is not the expected one.
#
# With WORD only the lines that contain it are used. The lines with `remade`
# make a tree again, which takes about five minutes each; they are skipped
# unless WORD is `remade`. The lines with `library` prove a part of Rattle's
# library again; they are skipped unless WORD is `library`.
kit=$(cd "$(dirname "$0")/.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd); work=${WORK:-$made/rattle-work}/faults-$1; p=$1; bad=0 n=0; [ "$p" ] || { sed -n 2,14p "$0"; exit 2; }
R=${RATTLE_SOURCE:-${RATTLE_TREE:-$kit/../rattle}/rattle} LIB=${RATTLE_LIB:-$made/rattle-library}
no() { echo "NOT AS IT SHOULD BE: $*"; bad=1; }
plant() { # FILE CHANGE ; if FILE is `accept` or `rm`, that is the change
  local f=$work/kit/${1//@/$p}; case $1 in accept) "$work/kit/rattle/prove.sh" "$p" accept > /dev/null || no "accept: $line"; return;; rm) rm "$work/kit/$2"; return;; rattle:*) f=$work/rattle/${1#*:};; esac
  cp "$f" "$work/before"; (cd "$work/kit" && sed -i "${2// ;; /$'\n'}" "$f"); ! cmp -s "$work/before" "$f" || no "nothing is changed in $f: $line"; }
while IFS= read -r line; do
  mapfile -t f <<< "${line// :: /$'\n'}"; [[ " ${f[0]} " = *" $p "* ]] || continue; step=${f[1]} words=${f[2]//@/$p}; case "$2,$step" in remade,remade* | library,library\ *) ;; *,remade* | *,library\ *) continue;; *) [[ $line = *"$2"* ]] || continue;; esac
  n=$((n + 1)); rm -rf "${work:?}"; mkdir -p "$work/kit"; cp -r "$kit"/{make.sh,checked,trusted,loop,rattle} "$work/kit/"; export MADE=$made RATTLE_SOURCE=$R RATTLE_LIB=$LIB RATTLE_BINARY=${RATTLE_BINARY:-$R/build/rattle}
  if [[ $step = library\ * ]]; then mkdir "$work/rattle"; ln -s "$R"/* "$work/rattle/"; rm "$work/rattle/examples"; cp -r "$R/examples" "$work/rattle/"; mkdir "$work/library"; for x in "$LIB"/*; do [ "${x%.cache}" != "$x" ] || cp -r "$x" "$work/library/"; done; RATTLE_SOURCE=$work/rattle RATTLE_LIB=$work/library; fi
  for ((i = 3; i < ${#f[@]}; i += 2)); do plant "${f[i]}" "${f[i + 1]}"; done
  if [[ $step = library\ * ]]; then step=${step#library }; "$work/kit/rattle/compiler.sh" library > "$work/library.out" 2>&1 || { no "the library is not proved: $(tail -3 "$work/library.out"): $line"; continue; }; fi
  if [[ $step = remade* ]]; then step=${step#remade }; tree=$(awk -v p="$p" 'p == $NF {print $1}' "$kit/rattle/programs.list")
    MADE=$work/made; mkdir -p "$MADE/trees" "$MADE/tmp"; for x in "$made"/*; do case ${x##*/} in trees | tmp) ;; *) ln -s "$x" "$MADE/";; esac; done
    "$work/kit/make.sh" -1 "$tree" > "$work/make.out" 2>&1 || { no "make.sh does not make the tree: $(tail -3 "$work/make.out"): $line"; continue; }; echo "$(tail -1 "$work/make.out")"; fi
  out=$(WORK=$work "$work/kit/rattle/prove.sh" "$p" 2>&1); code=$?; last=$(tail -1 <<< "$out"); said="$p: NO VERDICT, at $step: " want=1; [ "$step" != accepted ] || said="$p: " want=0
  if [ $code = $want ] && [[ $last = "$said"*"$words"* ]]; then echo "as it should be, ${last:0:260}"; else no "status $code, $last: $line"; fi
done < "$kit/rattle/faults.list"
rm -rf "${work:?}"; [ $n != 0 ] || no "faults.list has no such line for $p"; echo "$p: $n changes, $([ $bad = 0 ] && echo "all as they should be" || echo "NOT ALL as they should be")"; exit $bad
