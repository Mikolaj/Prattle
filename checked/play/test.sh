#!/bin/bash
# usage: checked/play/test.sh ; plays with three of the ten everyday programs,
# the student loan and the water bill, with lines from a pipe, and compares the
# output; then with two programs that have a planted mistake, and with lines
# that cannot be understood. It ends with an error if an answer is not the
# expected one.
here=$(cd "$(dirname "$0")" && pwd); kit=$(cd "$here/../.." && pwd); made=$(cd "${MADE:-$kit/made}" && pwd) || exit 2; w=$made/play/test; rm -rf "$w"; mkdir -p "$w"; bad=0
# so that no temporary folder there is from a GHC of another user
export MADE=$made/play/sessions; mkdir -p "$MADE/tmp"
# the lines of stdin are typed
play() { "$here/play.sh" "$@" 2>&1 | sed 's/^> *//'; }
# NAME FILE WORDS.. ; the file has to have each of the words, but none of those
# after a `!`
want() {
  n=$1 f=$2 miss=; shift 2
  for x; do case $x in '!'*) ! grep -qF -- "${x#!}" "$f" || miss="$miss [there is ${x#!}]" ;; *) grep -qF -- "$x" "$f" || miss="$miss [$x]" ;; esac; done
  if [ -z "$miss" ]; then echo "ok    $n"; else echo "WRONG $n:$miss"; tail -12 "$f" | sed 's/^/        /'; bad=1; fi; }
# those of sessions that have ended; the name of a folder of GHC has the number
# of its process
folders() { for f in "$MADE"/tmp/ghc*_tmp_* "$MADE"/play/tmp.*; do p=${f##*/ghc} p=${p%%_*}; [ ! -d "$f" ] || [ -d "/proc/$p" ] || echo "$f"; done; }
began=$(date +%s) before=$(folders)
printf '%s\n' 'payslip 1500 ["Mon 08:00-16:30","Sun 10:00-12:00"]' examples sentences test 'check p_oneHour' 'check all' 'p_oneHour 1500 3' cases quit | play Payslip > "$w/payslip"
want Payslip "$w/payslip" "This is the program payslip" "Hours 10:30" "Pay 172.50" "as in your wish" "!NOT AS IN YOUR WISH" "!NO, it does not hold" "Yes, it held for all" "Yes, it holds for this input." "Goodbye."
printf '%s\n' 'cutPlan "96" "1/8" ["30 1/3","100"]' 'cutPlan "48" "1/8" ["24","6/16","24"]' examples test quit | play CutPlan > "$w/cutplan"
want CutPlan "$w/cutplan" "Left: cannot read: 30 1/3" "Board 2: 24; left 24" "as in your wish" "!NOT AS IN YOUR WISH" "!NO, it does not hold" "Yes, it held for all"
printf '%s\n' 'mine = [Item "TEA" "Breakfast tea" 240 3]' 'receipt mine ["TEA*4", "-TEA"]' examples test quit | play Receipt > "$w/receipt"
want Receipt "$w/receipt" "Item is written: Item code name price every" "Breakfast tea      3     7.20" "as in your wish" "!NOT AS IN YOUR WISH" "!NO, it does not hold" "Yes, it held for all"
# two programs with a planted mistake: one that the customer's examples show,
# and one that only the properties show
planted() { # NAME, a sed script that changes one line of the program; prints the path of the changed program
  mkdir -p "$w/$1"; sed "$2" "$kit/scenarios/$1/$1.hs" > "$w/$1/$1.hs"; [ "$(diff "$kit/scenarios/$1/$1.hs" "$w/$1/$1.hs" | grep -c '^>')" = 1 ] && echo "$w/$1/$1.hs" || echo "not planted: $2" >&2; }
printf '%s\n' examples test quit | play "$(planted Payslip 's/\[0 \.\. 23\]/[0 .. 24]/')" "$kit/scenarios/Payslip/PayslipProps.hs" "$kit/scenarios/Payslip/wish.txt" > "$w/wrong1"
want "Payslip with the hour 24" "$w/wrong1" "NO, it does not hold. The computer found this input:" "It called the program:" "24:00-" "!NOT AS IN YOUR WISH"
printf '%s\n' examples test quit | play "$(planted CutPlan 's/needed <= left board/needed < left board/')" "$kit/scenarios/CutPlan/CutPlanProps.hs" "$kit/scenarios/CutPlan/wish.txt" > "$w/wrong2"
want "CutPlan without an exact fit" "$w/wrong2" "NO, it does not hold. The computer found this input:"
# lines of somebody who has never typed one: each gets an answer in plain words,
# and the next line works
printf '%s\n' 'payslipp 1500 []' 'payslip 1500 ["Mon 08:00-16:30"' 'payslip "1500" []' 'payslip 1500 Mon' 'payslip 1500' 'payslip 1500 []' 'propertis' '1 + 1' '\r -> length (payslip r []) > 30' quit | play Payslip > "$w/slips"
want "lines with slips" "$w/slips" "I don't know the word payslipp. Did you mean payslip?" "I can't read this line" "of the wrong kind" "one more input" "Hours 0:00" "Did you mean properties?" "2" "!<interactive>" "!GHC-" "Yes, it held for all 1000 inputs"
# the student loan: its wish has no examples
printf '%s\n' 'deduction Plan2 Monthly 300000' 'deduction Plan5 Weekly 48076' examples check quit | play Loan > "$w/loan"
want "the student loan" "$w/loan" "Loan is written: Plan1, or Plan2" "a word or a piece that is called Paid; then a number" "!Put a text between" "The wish has no examples." "p_payslips: Yes, it held" "!NO, it does not hold" "Goodbye."
grep -A1 "^$" "$w/loan" | grep -qx 49 || { echo "WRONG the student loan: 3,000 pounds a month on Plan 2 are 49"; bad=1; }
# the water bill: one string of several lines is entered, and its examples are
# in a form that play.sh does not support
printf '%s\n' 'waterBill "bill 300.00\nmain 1000 1060\nRose 10 30\nShed 00095 00105\nPond 7 31\n"' examples 'check p_addsUp' 'check p_allMistakes' quit | play WaterBill > "$w/waterbill"
want "the water bill" "$w/waterbill" "This is the program waterBill" 'Rose 20 110.00\nShed 10 60.00\nPond 24 130.00\nloss 6\ntotal 60 300.00\n' "The wish has examples, in a form that cannot be tried here. Type wish to read them." "!The wish has no examples." "Yes, it held for all 1000 inputs" "!NO, it does not hold" "Goodbye."
echo "$(($(date +%s) - began)) s for eight sessions"
# the lines of two readers who saw only the screen, the first one an older
# version of it (typed/); this counts the lines that got no answer
typed() { # NAME
  f=$1; (cat "$here/typed/$f"; echo; echo quit) | play "$f" > "$w/typed.$f"; n=$(wc -l < "$here/typed/$f"); no=$(grep -c "I don't know the word\|I can't read this line\|Something in this line\|This is not finished\|GHC rejects this line" "$w/typed.$f")
  echo "lines typed by a person who saw only the screen, $f: $((n - no)) of $n have an answer"; [ $((10 * (n - no))) -ge $((8 * n)) ] && grep -q "Goodbye" "$w/typed.$f" || { echo "WRONG typed $f"; bad=1; }; }
typed Receipt; typed Loan
n=$(folders | grep -cvxF -- "${before:-none}"); [ "$n" = 0 ] || { echo "WRONG a session leaves its folder of temporary files: $n more than before"; bad=1; }
[ $bad = 0 ] && echo "play: done"; exit $bad
