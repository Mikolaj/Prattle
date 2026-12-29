#!/bin/sh
# usage: checked/properties.sh [MODULE..]
#
# Prints for each property of checked/properties/MODULEProps.hs, by default
# of all modules, the result of QuickCheck and whether AnTT proves it. For
# the proof AnTT checks the tree MODULEprops of MADE, which make.sh
# makes and prove.sh checks. The marks above a property are explained in
# properties/verdicts.py. Without a MODULE it also lists the programs that have
# no properties, with the reason for each from properties/without.list.
#
# usage: checked/properties.sh wrong [MODULE..]
#
# Tests each wrong version of a program, a line of properties/wrong/MODULE.txt
# (wrong.py), against its properties. One of them has to notice each version,
# except those that have a mark with the reason. A version under which every run
# ends too late has no answer, which does not count as noticed. A module without
# such a file has its reason in properties/wrong/without.list.
#
# usage: checked/properties.sh allowed [MODULE..]
#
# Tests each version of properties/allowed/MODULE.txt, which the wish or the
# purpose of the program allows although its answers differ, against the
# properties. Each property has to accept it, otherwise it is too detailed.
#
# usage: checked/properties.sh others [MODULE..]
#
# Changes each function that the properties name at one to three small
# inputs. It prints how many of the changed functions no property refuses, with
# some of them. The marks in the module are lines of these forms:
#
#   -- free up to NUMBER: FUNCTION: REASON
#       why it is a free choice that no property refuses some of them, at
#       most so many
#   -- fixed: FUNCTION: REASON
#       why there is only one right answer; needed where the properties
#       refuse all changed functions, since the module may then fix the
#       function completely, accidents included
#   -- no answer: FUNCTION: REASON
#       why none was tried, or why some had no answer in time
#   -- no answer up to NUMBER: FUNCTION: REASON
#       why at most so many, and not all, had no answer in time
#
# Only `no answer` without a number excuses that none was tried. If there are
# also some that no property refuses, both lines are needed, `free` and one of
# the last two. That not all were tried is excused by any of these lines except
# `fixed`. A run that dies, or a property that refuses the unchanged function,
# is not excused by any.
#
# usage: checked/properties.sh bite
#
# Tests the harness, or that in HARNESS, on claims that are false, idle, silent
# or without an answer.
#
# Variables:
#
#   SEED=n COUNT=n   other tests than those of seed 72, 500 for each property
#   ROWS=1           a line for each verdict instead of text, with tabs
#                    between the fields: KIND, NAME, passed, failed or none,
#                    WHAT was printed, and, where a mark expects a failure,
#                    `expected: REASON`. KIND is property, property-theorem,
#                    wrong, allowed or changed. The names do not depend on
#                    the results, so that the next run has them too.
#   PROPERTIES_OUT   the folder for the compiled files and the output, by
#                    default MADE/properties: two calls at once need two
#
# If a part of the run dies, for whatever reason, the last line is `STOP: ..`
# instead of the count, and none of the earlier output counts.
kit=$(cd "$(dirname "$0")" && pwd); p=$kit/properties; export MADE=$(cd "${MADE:-$kit/../made}" && pwd) CPUS="${CPUS:-0}"; out=${PROPERTIES_OUT:-$MADE/properties}; mkdir -p "$out"
row() { # KIND NAME VERDICT WHAT REASON ; REASON is that of its mark, or empty
  if [ "$ROWS" = 1 ]; then printf '%s\t%s\t%s\t%s%s\n' "$1" "$2" "$3" "$4" "${5:+$(printf '\texpected: %s' "$5")}"
  # not with `echo`, which interprets a \n in the text
  elif [ "$5" ]; then printf '%s\n' "$2: $4; as expected: $5"; elif [ "$3" = passed ]; then printf '%s\n' "$2: $4"; else printf '%s\n' "$2: $4; NOT AS EXPECTED"; fi; }
# the lines of a log that say how the run ended
why() { grep -m1 -A1 'rror\|^STOP\|memory' "$1" | tr '\n\t' '  ' | sed 's/ *$//' | cut -c1-400 | grep . || tail -1 "$1" | cut -c1-400; }
# there are hundreds of these programs, of half a megabyte each, and the next
# run links them again. That of `test` is kept, since linking it again costs 0.4
# to 0.8 s
ended() { case $what in wrong | allowed) rm -f "$d/${m}Props";; others) rm -f "$o/$m";; esac; echo "end: $what $m $n"; exit; }
# FOLDER EXPRESSION ; whether EXPRESSION has another value in the version of the
# program in this folder than in the program
answers() {
  of=$("$p/of.sh" "$m"); for x in "$kit/programs" "$1"; do "$kit/on" "${GHC_TREE:-$kit/../../ghc}/_build/stage1/bin/ghc" -XGHC2024 -XMultiWayIf -package-env - -clear-package-db -global-package-db -w -v0 -i"$x:$kit/programs" -e "$2" "$x/$of.hs" 2>&1; done > "$1/differs"
  [ "$(wc -l < "$1/differs")" = 2 ] && [ "$(uniq "$1/differs" | wc -l)" = 2 ]; }
marks() { sed -n "s|^-- $1: $g: ||p" "$p/${m}Props.hs" | sed 's/$/;/' | tr '\n' ' ' | sed 's/; $//'; }
# WORDS ; sets `free` to the reasons for as many survivors as the WORDS say; if
# the marks allow fewer, it is empty and `more` is set
free() {
  most=$(sed -n "s|^-- free up to \([0-9]*\): $g: .*|\1|p" "$p/${m}Props.hs" | sort -n | tail -1); n_=$(echo "$1" | sed -n 's/^[^:]*[ ,]\([0-9][0-9]*\) that no property refuses.*/\1/p'); free= more=
  [ -z "$most" ] || if [ "${n_:-0}" -le "$most" ]; then free="${n_:-0} of up to $most: $(marks 'free up to [0-9]*')"; else more="more than the $most that its mark allows: "; fi; }
# WORDS ; sets `late` to the reasons why some of the changed functions had no
# answer: from the mark without a number, or from the one with a number, if at
# most so many had none and at least one had an answer
late() {
  late=$(marks 'no answer'); most=$(sed -n "s|^-- no answer up to \([0-9]*\): $g: .*|\1|p" "$p/${m}Props.hs" | sort -n | tail -1); [ -z "$late" ] && [ "$most" ] || return 0
  a_=$(echo "$1" | sed -n 's/.*, \([0-9]*\) without an answer in time.*/\1/p'); c_=$(echo "$1" | sed -n 's/^\([0-9]*\) changed functions.*/\1/p')
  [ "$a_" ] && { [ "$a_" -gt "$most" ] || [ "$a_" -ge "${c_:-0}" ]; } || late="${a_:-0} of up to $most: $(marks 'no answer up to [0-9]*')"; }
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
          *': NOT TRIED'*) row changed "$m.$f" none "$w" "$(marks 'no answer')";;
          *', 0 that no property refuses, '*' without an answer in time') late "$w"; row changed "$m.$f" none "$w" "$late";;
          # functions that may survive may also not have been tried
          *' in time, 0 that no property refuses') late "$w"; row changed "$m.$f" none "$w" "${late:-$free}";;
          *', 0 that no property refuses') fixed=$(marks fixed) mark=$(for x in 'no answer' 'no answer up to [0-9]*'; do marks "$x"; done); [ -z "$mark" ] || echo "note: $m.$f has an answer to each, and a mark: $mark"
            if [ -n "$free" ]; then row changed "$m.$f" failed "a line \`free\` says that something is left open, and the properties refuse all: $w"
            elif [ -n "$fixed" ]; then row changed "$m.$f" passed "$w; one right answer: $fixed"; else row changed "$m.$f" failed "the properties may fix it completely, and no line says why: $w"; fi;;
          *' that no property refuses'*) if [ -n "$(marks fixed)" ]; then row changed "$m.$f" failed "a line \`fixed\` says that there is one right answer, and no property refuses others: $w"; else
            case $l in *' without an answer in time: '*) late "$w"; row changed "$m.$f" failed "$more$w" "${free:+${late:+$free; $late}}";; *) row changed "$m.$f" failed "$more$w" "$free";; esac; fi;;
          *) row changed "$m.$f" failed "FAILED, others.sh ends with $code: $(why "$o/$m.log")";; esac; done;;
    wrong | allowed) d=$out/$what/$m.$n; mkdir -p "$d"; w=$m.$(sed -n "${n}p" "$p/$what/$m.txt" | cut -f1); mark=$(sed -n "${n}p" "$p/$what/$m.txt" | cut -sf4)
      python3 "$p/wrong.py" "$m" "$n" "$d" "$what" > "$d/log" 2>&1 || { row "$what" "$w" failed "no such place in the program: $(tail -1 "$d/log")"; ended; }
      "$p/test.sh" "$d" "${m}Props" "$d" > "$d/log" 2>&1 || { row "$what" "$w" failed "GHC refuses it"; ended; }
      MEMORY=1048576 "$kit/on" -t 120 "$d/${m}Props" "${SEED:-72}" "${COUNT:-500}" 1 > "$d/said" 2>&1; code=$?
      by=$(grep ': FAILED' "$d/said" | sed 's/:.*//; s/ at .*//; s/.*\.//' | uniq | paste -sd' ' -)
      if [ "$what" = allowed ]; then
        if [ -n "$by" ]; then row allowed "$w" failed "TOO DETAILED: $by refuses it, and it is allowed: $(grep -m1 ': FAILED' "$d/said" | cut -c1-200)"
        elif [ $code = 3 ]; then row allowed "$w" none "a property says nothing about it: $(grep -m1 ': idle\|: silent\|: no answer' "$d/said" | cut -c1-200)"
        elif [ $code != 0 ]; then row allowed "$w" none "the test program ends with $code: $(why "$d/said")"
        elif ! answers "$d" "$(sed -n "${n}p" "$p/allowed/$m.txt" | cut -sf5)"; then row allowed "$w" failed "it gives the same answer at its example, so it tests nothing: $(grep -m1 -A1 error "$d/differs" | tr '\n' ' ' | grep . || tail -1 "$d/differs")"
        else row allowed "$w" passed "$(grep -c ': passed' "$d/said") properties accept it; allowed: $mark"; fi; ended; fi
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
  allowed) shift; for m in ${*:-$(all)}; do [ ! -s "$p/allowed/$m.txt" ] || seq "$(grep -c '' "$p/allowed/$m.txt")" | sed "s/^/allowed $m /"; done | run > "$said"
    ends allowed "$(c '; allowed: ') versions that are allowed and that every property accepts";;
  wrong) shift; ms=${*:-$(all)}; for m in $ms; do [ ! -s "$p/wrong/$m.txt" ] || seq "$(grep -c '' "$p/wrong/$m.txt")" | sed "s/^/wrong $m /"; done | run > "$said"
    bare wrong wrong/without.list "no wrong versions" $(for m in $ms; do [ -s "$p/wrong/$m.txt" ] || echo "$m"; done) >> "$said"
    ends wrong "$(grep -vc '^note: \|^end: \|: no wrong versions' "$said") versions, $(c ': noticed') noticed, $(c ': PASSES ALL; as expected') pass and $(c ': no answer.*; as expected') have no answer as expected";;
  # the files that the trees are linked with are from another printer or GHC
  # than the current one, or have a cut or a row that `check` did not pass
  *) said_=$("$kit/../make.sh" same tools plugin library primitives check 2>&1) && OLD= || OLD=$(echo "$said_" | grep . | tail -1 | grep .) || OLD="make.sh same ends with an error"; export OLD
    with=$(for m in $(all); do "$p/of.sh" "$m"; done); none=" $(echo $(for f in "$kit"/programs/*.hs; do basename "$f" .hs; done | grep -vxF "$with")) "
    for m in ${*:-$(all)}; do case $none in *" $m "*) ;; *) echo "test $m";; esac; done | run > "$said"
    bare property without.list "no properties" $(for m in $none; do case " ${*:-$m} " in *" $m "*) echo "$m";; esac; done) >> "$said"
    ends properties "$(sed -n 's/^\([A-Za-z0-9_]*\.p_[^ :]*\).*/\1/p' "$said" | sort -u | wc -l) properties, $(sed -n 's/^\([A-Za-z0-9_]*\.p_[^ :]*\).*; proved$/\1/p' "$said" | sort -u | wc -l) proved, $(sed -n 's/^\([A-Za-z0-9_]*\.p_[^ :]*\).*; proved, under a condition: .*/\1/p' "$said" | sort -u | wc -l) proved under a condition, $(sed -n 's/^\([A-Za-z0-9_]*\.p_[^ :]*\).*; not proved: .*/\1/p' "$said" | sort -u | wc -l) not proved, with the reason";;
esac
