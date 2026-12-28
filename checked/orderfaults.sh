#!/bin/bash
# usage: checked/orderfaults.sh ; makes histories in separate repositories under
# MADE, some right and others with a planted fault, and runs checked/order.sh on
# each. It ends with an error if a result is not the expected one, or if one of
# the right orders is called wrong.
here=$(cd "$(dirname "$0")" && pwd); made=$(cd "${MADE:-$here/../made}" && pwd) || exit 2; w=$made/orderfaults; rm -rf "$w"; mkdir -p "$w"; bad=0
# independent of the user's settings for git, and of a hook that may run this
# script
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1; unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
new() { r=$w/$1; mkdir -p "$r"; cd "$r" || exit 2; git init -q -b main .; git config user.name T; git config user.email t@example.org; git config commit.gpgsign false; git config core.hooksPath /dev/null; t=0
  printf 'example Stamps\n  wish WISH.txt\n  spec StampsProps.hs\n  code Stamps.hs\n%s\n' "$2" > "$w/$1.list"; }
save() { t=$((t + 60)); git add -A; GIT_AUTHOR_DATE="2027-01-01T10:$((t / 60 + 10)):00Z" GIT_COMMITTER_DATE="2027-01-01T10:$((t / 60 + 10)):00Z" git commit -q -m "$1"; }
wish() { echo "Module Stamps, function stamps :: Integer -> [Integer]: the fewest stamps of 1, 5 and 7 cents that give an amount." > WISH.txt; }
spec() { printf -- '-- | Stamps.\nmodule StampsProps where\n\nimport Say\nimport Stamps\n\ntotal :: [Integer] -> Integer\ntotal = foldr (+) 0\n\n-- The stamps give the amount.\np_amount :: Integer -> Say\np_amount n = is (n < 0) \\/ is (total (stamps n) == n)\n\n-- Only stamps that there are.\np_kinds :: Integer -> Say\np_kinds n = each (stamps n) (\\s -> is (s `elem` [1, 5, 7]))\n' > StampsProps.hs; }
code() { printf 'module Stamps (stamps) where\n\nstamps :: Integer -> [Integer]\nstamps n\n  | n >= 7 = 7 : stamps (n - 7)\n  | n >= 5 = 5 : stamps (n - 5)\n  | n >= 1 = 1 : stamps (n - 1)\n  | otherwise = []\n' > Stamps.hs; }
more() { printf '\n%s\np_short :: Integer -> Say\np_short n = is (n < 0) \\/ is (length (stamps n) < 8 + fromInteger n)\n' "$1" >> StampsProps.hs; }
# NAME EXIT WORDS.. : the output of order.sh for the repository has to have each
# of the words
want() {
  n=$1 e=$2; shift 2; REPO=$w/$n LIST=$w/$n.list "$here/order.sh" > "$w/$n.said" 2>&1; got=$?; miss=; for x; do grep -qF -- "$x" "$w/$n.said" || miss="$miss [$x]"; done
  if [ $got = $e ] && [ -z "$miss" ]; then echo "ok    $n: exit $got, $(head -1 "$w/$n.said" | sed "s@CONDITIONAL: @condition: @")"; else echo "WRONG $n: exit $got, wanted $e$miss"; sed 's/^/        /' "$w/$n.said"; bad=1; fi; }

new right; wish; save "The wish"; spec; save "The properties"; code; save "The program"; want right 0 "Stamps: spec first" "2 blind" "0 with the code in view"
new code-first; code; save "The program"; wish; spec; save "The spec"; want code-first 1 "WRONG ORDER" "the wish was not there before the code" "no property was there before the code" "2 with the code in view"
new one-commit; wish; spec; code; save "All"; want one-commit 1 "WRONG ORDER" "IN ONE COMMIT WITH CODE"
new weakened; wish; spec; save "The spec"; code; save "The program"; sed -i 's/n >= 5 = 5/n >= 6 = 5/' Stamps.hs; sed -i 's/is (total (stamps n) == n)/is (total (stamps n) <= n)/' StampsProps.hs; save "Faster"; want weakened 1 "WRONG ORDER" "spec and code changed in one commit" "1 blind" "1 with the code in view"
# a helper is a part of the property: here `total` is changed and p_amount is
# not
new helper; wish; spec; save "The spec"; code; save "The program"; echo '-- faster' >> Stamps.hs; sed -i 's/^total = foldr (+) 0/total _ = 0/' StampsProps.hs; save "Faster"; want helper 1 "WRONG ORDER" "spec and code changed in one commit" "1 blind: "
new called-blind; wish; spec; save "The spec"; code; save "The program"; more "-- blind: it takes few stamps."; save "One more property"; want called-blind 1 "SAYS BLIND, but the code was in the tree: p_short" "2 blind: "
# the customer wants something else, and changes the spec first, in a separate
# commit; that is no fault, and the property counts as written with the code
# there
new second-thoughts; wish; spec; save "The spec"; code; save "The program"; more "-- It takes few stamps."; save "The customer wants few stamps"; want second-thoughts 0 "Stamps: spec first" "2 blind: " "1 with the code in view: "
# the file of the wish begins as a copy of an old file that stays: the history
# of the old file is not that of the wish
new copy; mkdir old; wish; cp WISH.txt old/OTHER.txt; rm WISH.txt; save "Another wish"; code; save "The program"; cp old/OTHER.txt WISH.txt; spec; save "The spec"; want copy 1 "WRONG ORDER" "the wish was not there before the code"
# the program exists under another name first
new renamed; code; git mv -f Stamps.hs X.hs 2> /dev/null || mv Stamps.hs X.hs; save "A program"; wish; spec; save "The spec"; git mv X.hs Stamps.hs; save "Its name"; want renamed 1 "WRONG ORDER" "no property was there before the code"
# the lines of the spec are wrapped again in the commit of the code: this is no
# change
new wrapped; wish; spec; save "The spec"; code; fold -s -w 40 WISH.txt > W; mv W WISH.txt; save "The program"; want wrapped 0 "Stamps: spec first" "2 blind"
new no-code-yet; wish; spec; save "The spec"; want no-code-yet 0 "Stamps: the spec is there, and no code yet" "2 blind" "waiting for their code: Stamps"
new no-wish-yet; spec; save "The properties"; want no-wish-yet 1 "WRONG ORDER"
new code-elsewhere "  order imitated"; wish; spec; save "The spec"; want code-elsewhere 0 "Stamps: imitated; the code is not in the history; 2 without evidence in git" "0 blind"
new not-listed "classes codes.list"; wish; spec; save "The spec"; code; echo 'customer | props/ | 2 | *Props.hs' > codes.list; save "The program"; sed 's/Stamps/Coins/g' StampsProps.hs > CoinsProps.hs; save "Properties of something else"; want not-listed 1 "Stamps: spec first" "NO EXAMPLE NAMES CoinsProps.hs"
# the files were copied from another folder, unchanged: what counts is when they
# were written there
copied() { mkdir first; wish; spec; mv WISH.txt StampsProps.hs first; save "The spec"; code; mv Stamps.hs first; save "The program"; cp first/* .; }
from() { sed -i 's@^  wish .*@  wish WISH.txt<first/WISH.txt@; s@^  spec .*@  spec StampsProps.hs<*irst/StampsProps.hs@; s@^  code .*@  code Stamps.hs<first/Stamps.hs@' "$w/$1.list"; }
new copied; from copied; copied; save "All of it, elsewhere"; want copied 0 "Stamps: spec first" "2 blind"
new copied-unsaid; copied; save "All of it, elsewhere"; want copied-unsaid 1 "WRONG ORDER" "IN ONE COMMIT WITH CODE"
new copied-weaker; from copied-weaker; copied; sed -i 's/== n)/<= n)/' StampsProps.hs; save "All of it, elsewhere"; want copied-weaker 1 "WRONG ORDER" "spec and code changed in one commit" "1 blind"
# a property is made stronger, and whoever changes the code then restores its
# first, weaker version: that version existed before, but restoring it is a
# change all the same
new taken-back; wish; spec; sed -i 's/== n)/<= n)/' StampsProps.hs; save "The spec"; spec; save "A better spec"; code; save "The program"; sed -i 's/== n)/<= n)/' StampsProps.hs; sed -i 's/n >= 5 = 5/n >= 6 = 5/' Stamps.hs; save "Faster"; want taken-back 1 "WRONG ORDER" "spec and code changed in one commit"
# the spec is committed on one branch and the code on another one, so that the
# branch of the spec does not show whether its author had seen the code
new beside; echo Stamps > README; save "A page"; git checkout -q -b spec; wish; spec; save "The spec"; git checkout -q main; code; save "The program"; git merge -q --no-edit spec > /dev/null; want beside 1 "WRONG ORDER" "the wish was not there before the code" "on a branch without the code"
# an example that was made in the history of another repository is not checked,
# and order.sh says so; without the line `history` the same example is wrong
new elsewhere "  history 0123456789012345678901234567890123456789"; wish; spec; code; save "All"; want elsewhere 0 "CONDITIONAL: " ": Stamps" "0 examples, 0 not in the order"
new here; wish; spec; save "The spec"; code; save "The program"; echo "  history $(git rev-parse HEAD)" >> "$w/here.list"; want here 0 "Stamps: spec first" "1 examples, 0 not in the order"
git clone -q --depth 1 "file://$w/right" "$w/shallow"; cp "$w/right.list" "$w/shallow.list"; want shallow 1 "STOP: this clone has only a part of the history"
[ $bad = 0 ] && echo "faults of the order: done"; exit $bad
