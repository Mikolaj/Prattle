#!/bin/sh
# usage: scenarios/scenarios.sh examples|own|wrong|property [NAME..]
#
# Tests the everyday programs of scenarios/NAME/, by default all: the wish of a
# customer, wish.txt; the properties that the customer wrote without having seen
# a program, NAMEProps.hs; and the program that another author wrote from the
# wish, NAME.hs.
#
# - examples: whether the program answers the examples of the wish as they say.
# - property: what QuickCheck reports for each property.
# - wrong: whether each wrong version of wrong.json is refused by the property
# that its line names. It also fails if only others refuse it. A version that
# passes all properties has its reason there, `passes`; one that only rare
# inputs show has a larger number of tests there, `tests`.
# - own: whether each property refuses some other answer of the program, so that
# it can fail at all, and whether no simple change of the whole program has all
# the properties (checked/properties/harness/Own.hs). A change that the customer
# allows is a line of free.list.
#
# It prints a line for each verdict: KIND, NAME, passed, failed or none, WHAT
# was reported, and, if a list expects a failure, `expected: REASON`, with tabs
# between them. KIND is examples, own, scenario-wrong or scenario-property. The
# names do not depend on what was found.
#
# SEEDS="72 5" and COUNT=1000 are for the tests of property and
# wrong. CASES=4000 and BUDGET=100 are for own: the runs of each property, and
# about half of the seconds for a module. SCENARIOS is another folder of such
# programs with its lists. SCENARIOS_OUT is the folder for what is compiled and
# reported, by default MADE/scenarios.
#
# If a part of the run is killed or crashes, for any reason, the last line is
# `STOP: ..` instead of the count, and nothing that was printed before counts.
kit=$(cd "$(dirname "$0")/.." && pwd); export SCENARIOS=$(cd "${SCENARIOS:-$kit/scenarios}" && pwd) MADE=$(cd "${MADE:-$kit/made}" && pwd) CPUS="${CPUS:-0}"; out=${SCENARIOS_OUT:-$MADE/scenarios}
# one program, on the CPU of this slot of xargs; `end NAME` is its last line
if [ "$1" = -1 ]; then
  export CPUS=$(echo "$CPUS" | cut -d, -f$((SLOT + 1))); exec python3 "$kit/scenarios/scenarios.py" "$2" "$3" "$out/$2/$3"; fi
case $1 in examples | own) kind=$1;; wrong | property) kind=scenario-$1;; *) sed -n '2,32s/^# //p' "$0"; exit 2;; esac
# a separate file for each call
what=$1; shift; mkdir -p "$out"; said=$out/$what.said-$(echo "$*" | tr ' /' '--')
ms=${*:-$(cd "$SCENARIOS" && for f in */wish.txt; do echo "${f%/*}"; done)}
for m in $ms; do echo "$what $m"; done | xargs -r -P "$(echo "$CPUS" | tr , '\n' | wc -l)" --process-slot-var=SLOT -L1 "$kit/scenarios/scenarios.sh" -1 > "$said"
grep -v '^end ' "$said" | sort
for m in $ms; do grep -qxF "end $m" "$said" || dead="$dead $m"; done
[ -z "$dead" ] || { echo "STOP: these runs did not finish, so no verdict counts:$dead"; exit 1; }
echo "$(grep -vc '^end ' "$said") rows of $kind"
