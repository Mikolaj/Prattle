#!/bin/sh
# usage: scenarios/scenarios.sh examples|own|wrong|property [NAME..] ; tests the
# everyday programs of scenarios/NAME/, by default all.
#
# usage: scenarios/scenarios.sh names ; prints the names of the programs, a line
# for each.
#
# Each program has the wish of a customer, wish.txt; the properties that the
# customer wrote without having seen a program, NAMEProps.hs; and the program,
# which another author wrote from the wish, NAME.hs.
#
#   examples  does the program answer the examples of the wish as they say?
#   property  what does QuickCheck say about each property?
#   wrong     is each wrong version of wrong.json refused by the property that
#             its line names? One that only other properties refuse fails too.
#             A version that passes all has the reason in its line, `passes`;
#             one that only rare inputs show has a larger number of tests,
#             `tests`
#   own       does each property refuse some other answer of the program, so
#             that it can fail at all? And is there no simple change of the
#             whole program that has all the properties
#             (checked/properties/harness/Own.hs)? A change that the customer
#             leaves free is a line of free.list
#
# It prints a line for each verdict, with tabs: KIND, NAME, passed, failed or
# none, WHAT was said, and `expected: REASON` if a list expects a failure. KIND
# is examples, own, scenario-wrong or scenario-property. The names do not depend
# on what was found.
#
# If a part of the run dies, for whatever reason, the last line is `STOP: ..`
# and not the count, and nothing that was said before counts.
#
# These come from the environment:
#
#   SEEDS="72 5" COUNT=1000   the tests of property and wrong
#   CASES=4000 BUDGET=100     for own: the runs of each property, and about
#                             half of the seconds for a module
#   SCENARIOS                 another folder of such programs with its lists
#   SCENARIOS_OUT             the folder for what is compiled and said, by
#                             default MADE/scenarios
kit=$(cd "$(dirname "$0")/.." && pwd); export SCENARIOS=$(cd "${SCENARIOS:-$kit/scenarios}" && pwd) MADE=$(cd "${MADE:-$kit/made}" && pwd) CPUS="${CPUS:-0}"; out=${SCENARIOS_OUT:-$MADE/scenarios}
# one program, on the CPU of this slot of xargs; `end NAME` is its last line
if [ "$1" = -1 ]; then
  export CPUS=$(echo "$CPUS" | cut -d, -f$((SLOT + 1))); exec python3 "$kit/scenarios/scenarios.py" "$2" "$3" "$out/$2/$3"; fi
names() { (cd "$SCENARIOS" && for f in */wish.txt; do echo "${f%/*}"; done); }
case $1 in names) names; exit;; examples | own) kind=$1;; wrong | property) kind=scenario-$1;; *) sed -n '2,40s/^# //p' "$0"; exit 2;; esac
# a separate file for each call
what=$1; shift; mkdir -p "$out"; said=$out/$what.said-$(echo "$*" | tr ' /' '--')
ms=${*:-$(names)}
for m in $ms; do echo "$what $m"; done | xargs -r -P "$(echo "$CPUS" | tr , '\n' | wc -l)" --process-slot-var=SLOT -L1 "$kit/scenarios/scenarios.sh" -1 > "$said"
grep -v '^end ' "$said" | sort
for m in $ms; do grep -qxF "end $m" "$said" || dead="$dead $m"; done
[ -z "$dead" ] || { echo "STOP: these runs did not finish, so no verdict counts:$dead"; exit 1; }
echo "$(grep -vc '^end ' "$said") rows of $kind"
