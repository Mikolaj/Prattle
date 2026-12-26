#!/bin/sh
# usage: checked/properties.sh [MODULE..]
#        checked/properties.sh wrong [MODULE..]
#        checked/properties.sh others [MODULE..]
#        checked/properties.sh bite
#
# For each property of checked/properties/MODULEProps.hs, by default of all
# modules, this prints what QuickCheck reports, and whether AnTT proves the
# property. The proof is in the tree MODULEprops of MADE, which make.sh
# makes and prove.sh checks. The marks above a property are explained in
# properties/verdicts.py. Without a MODULE it also lists the programs that have
# no properties; properties/without.list has the reason for each.
#
# `wrong` runs the properties on each wrong version of a program, a line of
# properties/wrong/MODULE.txt (wrong.py). At least one of them has to notice it,
# except for versions that have a mark with the reason. A version on which every
# run takes too long has no answer, which does not count as noticed. A module
# without such a file has its reason in properties/wrong/without.list.
#
# `others` changes each function that the properties name at one to three small
# inputs. It reports how many of the changed functions no property refuses,
# and shows some of them. A line `-- free up to NUMBER: FUNCTION: REASON` in
# the module says that this is a free choice, for at most NUMBER of them,
# and why. If none was tried, or some had no answer in time, only a line `--
# no answer: FUNCTION: REASON` excuses it, also where no property refuses
# some others; then both lines are needed. If not all were tried, either line
# excuses it. Nothing excuses a run that crashes, or a property that refuses the
# original function.
#
# `bite` runs the harness, or the one in HARNESS, on claims that are false,
# idle, silent or without an answer.
#
# SEED=n and COUNT=n select other tests than the default, which is seed 72 and
# 500 tests for each property. PROPERTIES_OUT is the folder for what is compiled
# and reported, by default MADE/properties; two calls at the same time need two
# folders.
#
# With ROWS=1 there is a line for each verdict instead of text: KIND,
# NAME, passed, failed or none, WHAT was reported, and, if a mark expects
# a failure, `expected: REASON`, with tabs between them. KIND is property,
# property-theorem, wrong or changed. The names do not depend on what was found,
# so the next run has them too.
#
# If a part of the run is killed or crashes, for any reason, the last line is
# `STOP: ..` instead of the count, and nothing that was printed before counts.
kit=$(cd "$(dirname "$0")" && pwd); p=$kit/properties; export MADE=$(cd "${MADE:-$kit/../made}" && pwd) CPUS="${CPUS:-0}"; out=${PROPERTIES_OUT:-$MADE/properties}; mkdir -p "$out"
row() { # KIND NAME VERDICT WHAT REASON ; REASON is that of its mark, or empty
  if [ "$ROWS" = 1 ]; then printf '%s\t%s\t%s\t%s%s\n' "$1" "$2" "$3" "$4" "${5:+$(printf '\texpected: %s' "$5")}"
  # not with `echo`, which interprets a \n in the text
  elif [ "$5" ]; then printf '%s\n' "$2: $4; as expected: $5"; elif [ "$3" = passed ]; then printf '%s\n' "$2: $4"; else printf '%s\n' "$2: $4; NOT AS EXPECTED"; fi; }
# the lines of a log that say how the run ended
why() { grep -m1 -A1 'rror\|^STOP\|memory' "$1" | tr '\n\t' '  ' | sed 's/ *$//' | cut -c1-400 | grep . || tail -1 "$1" | cut -c1-400; }
ended() { echo "end: $what $m $n"; exit; }
marks() { sed -n "s|^-- $1: $g: ||p" "$p/${m}Props.hs" | sed 's/$/;/' | tr '\n' ' ' | sed 's/; $//'; }
# WORDS ; sets `free` to the reasons for as many survivors as the WORDS say; if
# the marks allow fewer, it is empty and `more` is set
free() {
  most=$(sed -n "s|^-- free up to \([0-9]*\): $g: .*|\1|p" "$p/${m}Props.hs" | sort -n | tail -1); n_=$(echo "$1" | sed -n 's/^[^:]*[ ,]\([0-9][0-9]*\) that no property refuses.*/\1/p'); free= more=
  [ -z "$most" ] || if [ "${n_:-0}" -le "$most" ]; then free="${n_:-0} of up to $most: $(marks 'free up to [0-9]*')"; else more="more than the $most that its mark allows: "; fi; }
# one module, or one wrong version of a program, on the CPU of this slot of
# xargs; the last line is `end: ` and the arguments
if [ "$1" = -1 ]; then
  export CPUS=$(echo "$CPUS" | cut -d, -f$((SLOT + 1))); what=$2 m=$3 n=$4
  case $what in
    test) : > "$out/$m.said"
      # the memory limit is the same for a wrong version
      if "$p/test.sh" "$out" "${m}Props" > "$out/$m.log" 2>&1; then MEMORY=1048576 "$kit/on" -t 600 "$out/${m}Props" "${SEED:-72}" "${COUNT:-500}" > "$out/$m.said" 2>&1; code=$?
      else code="GHC refuses the module: $(why "$out/$m.log")"; fi
      python3 "$p/verdicts.py" "$m" "$out/$m.said" "$code" || exit 1;;
    others) o=$out/others; mkdir -p "$o"; rm -f "$o/$m.names" "$o/$m.left"; "$p/others.sh" "$o" "$m" > "$o/$m.log" 2>&1; code=$?
      fs=$(cat "$o/$m.names" && cut -f1 "$o/$m.left") || { why "$o/$m.log"; exit 1; }
      set -f; for f in $fs; do g=$(printf %s "$f" | sed 's/[][\\.*^$|]/\\&/g'); l=$(grep "^$m\.$g[ :]" "$o/$m.log" | tail -1); w=${l#*: }; free "$w"
        case $l in *': FAILED, '*) row changed "$m.$f" failed "$w";;
          *': NOT TRIED'* | *', 0 that no property refuses, '*' without an answer in time') row changed "$m.$f" none "$w" "$(marks 'no answer')";;
          # functions that may survive may also not have been tried
          *' in time, 0 that no property refuses') why=$(marks 'no answer'); row changed "$m.$f" none "$w" "${why:-$free}";;
          *', 0 that no property refuses') row changed "$m.$f" passed "$w";;
          *' that no property refuses, '[0-9]*' without an answer in time: '*) late=$(marks 'no answer'); row changed "$m.$f" failed "$more$w" "${free:+${late:+$free; $late}}";;
          *' that no property refuses'*) row changed "$m.$f" failed "$more$w" "$free";;
          *) row changed "$m.$f" failed "FAILED, others.sh ends with $code: $(why "$o/$m.log")";; esac; done;;
    wrong) d=$out/wrong/$m.$n; mkdir -p "$d"; w=$m.$(sed -n "${n}p" "$p/wrong/$m.txt" | cut -f1); mark=$(sed -n "${n}p" "$p/wrong/$m.txt" | cut -sf4)
      python3 "$p/wrong.py" "$m" "$n" "$d" > "$d/log" 2>&1 || { row wrong "$w" failed "no such place in the program: $(tail -1 "$d/log")"; ended; }
      "$p/test.sh" "$d" "${m}Props" "$d" > "$d/log" 2>&1 || { row wrong "$w" failed "GHC refuses it"; ended; }
      MEMORY=1048576 "$kit/on" -t 120 "$d/${m}Props" "${SEED:-72}" "${COUNT:-500}" 1 > "$d/said" 2>&1; code=$?
      by=$(grep ': FAILED' "$d/said" | sed 's/:.*//; s/ at .*//; s/.*\.//' | uniq | paste -sd' ' -)
      if [ -n "$by" ]; then row wrong "$w" passed "noticed by $by"; [ -z "$mark" ] || echo "note: $w is noticed, and has a mark: $mark"
      elif case $code in 124 | 137 | 251) ;; 1) grep -q 'out of memory\|[Hh]eap overflow\|[Hh]eap exhausted\|[Ss]tack overflow' "$d/said";; 3) grep -q ': no answer' "$d/said";; *) false;; esac; then
        case $mark in 'no answer: '*) ;; *) mark=;; esac; row wrong "$w" none "no answer, the runs are out of time or memory" "${mark#no answer: }"
      elif [ $code != 0 ] && [ $code != 3 ]; then row wrong "$w" failed "the test program ends with $code: $(why "$d/said")"
      else case $mark in 'passes: '*) ;; *) mark=;; esac; row wrong "$w" failed "PASSES ALL" "${mark#passes: }"; fi;;
  esac; ended
fi
# a separate file for each call
mkdir -p "$out/said"; said=$out/said/of-$(echo "$*" | tr " /" "--")
run() { cat > "$said.asked"; xargs -r -P "$(echo "$CPUS" | tr , '\n' | wc -l)" --process-slot-var=SLOT -L1 "$kit/properties.sh" -1 < "$said.asked"; }
all() { (cd "$p" && ls ./*Props.hs | sed 's/^\.\///; s/Props\.hs$//'); }
# WHAT ; prints the lines and, except with ROWS, how many of them are not as
# expected
ends() {
  sed 's/ *$//' "$said.asked" | sort > "$said.a"; sed -n 's/^end: //p' "$said" | sed 's/ *$//' | sort > "$said.b"; dead=$(comm -23 "$said.a" "$said.b" | tr '\n' ',' | sed 's/,$//; s/,/, /g'); sed -i '/^end: /d' "$said"
  sort -o "$said" "$said"; cat "$said"; [ -z "$dead" ] || { echo "STOP: these runs did not finish, so no verdict counts: $dead"; return 1; }
  [ -s "$said" ] || { echo "$1: NOTHING WAS RUN"; return 1; }
  [ "$ROWS" != 1 ] || { echo "$(grep -c . "$said") rows of $1"; return; }
  n=$(grep -c 'NOT AS EXPECTED\|NOT PROVED' "$said"); echo "$2, $n not as expected"; [ "$n" = 0 ]; }
c() { grep -c "$1" "$said"; }
# KIND LIST WHAT MODULE.. ; prints for each module a line that it has none, with
# the reason from LIST
bare() {
  k=$1 f=$2 w=$3; shift 3; for m; do row "$k" "$m.none" failed "$w" "$(sed -n "s/^$m | //p" "$p/$f")"; done; }
case $1 in
  bite) "$p/test.sh" "$out" BiteProps "${HARNESS:-$p/harness}" "$p/bite" || exit 1; "$kit/on" "$out/BiteProps" > "$out/bite.said"; cat "$out/bite.said"
    awk -v all="$(grep -c '^p_.* ::' "$p/bite/BiteProps.hs")" '/^tests: / {next} {split($1, a, "_"); w = $2; sub(/,/, "", w); n++; if (w != a[2]) bad++; if (/slow1000/) {split($0, b, "tests: "); if (b[2] + 0 <= 1000) bad++}} END {if (n != all) bad += all - n; print n " claims, " bad + 0 " with another verdict than the one in the name"; exit bad > 0}' "$out/bite.said";;
  others) shift; for m in ${*:-$(all)}; do echo "others $m"; done | run > "$said"
    ends others "$(c 'changed functions') functions, $(c ', 0 that no property refuses$') without a survivor, $(c '; as expected: ') with a free choice or no answer";;
  wrong) shift; ms=${*:-$(all)}; for m in $ms; do [ ! -s "$p/wrong/$m.txt" ] || seq "$(grep -c '' "$p/wrong/$m.txt")" | sed "s/^/wrong $m /"; done | run > "$said"
    bare wrong wrong/without.list "no wrong versions" $(for m in $ms; do [ -s "$p/wrong/$m.txt" ] || echo "$m"; done) >> "$said"
    ends wrong "$(grep -vc '^note: \|^end: \|: no wrong versions' "$said") versions, $(c ': noticed') noticed, $(c ': PASSES ALL; as expected') pass and $(c ': no answer.*; as expected') have no answer as expected";;
  # the files that the trees are linked with are from another printer or GHC
  # than the current one, or have a cut or a row that `check` did not pass
  *) said_=$("$kit/../make.sh" same tools plugin library primitives check 2>&1) && OLD= || OLD=$(echo "$said_" | grep . | tail -1 | grep .) || OLD="make.sh same ends with an error"; export OLD
    with=$(for m in $(all); do "$p/of.sh" "$m"; done); none=" $(echo $(for f in "$kit"/programs/*.hs; do basename "$f" .hs; done | grep -vxF "$with")) "
    for m in ${*:-$(all)}; do case $none in *" $m "*) ;; *) echo "test $m";; esac; done | run > "$said"
    bare property without.list "no properties" $(for m in $none; do case " ${*:-$m} " in *" $m "*) echo "$m";; esac; done) >> "$said"
    ends properties "$(sed -n 's/^\([A-Za-z]*\.p_[^ :]*\).*/\1/p' "$said" | sort -u | wc -l) properties, $(sed -n 's/^\([A-Za-z]*\.p_[^ :]*\).*; proved$/\1/p' "$said" | sort -u | wc -l) proved, $(sed -n 's/^\([A-Za-z]*\.p_[^ :]*\).*; proved, under a condition: .*/\1/p' "$said" | sort -u | wc -l) proved under a condition, $(sed -n 's/^\([A-Za-z]*\.p_[^ :]*\).*; not proved: .*/\1/p' "$said" | sort -u | wc -l) not proved, with the reason";;
esac
