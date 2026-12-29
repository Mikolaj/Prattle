#!/bin/sh
# usage: make.sh COMMAND [WORD..]
#
#   suite WORD..  runs tests of GHC on the machine, on all of CPUS, and prints
#                 a line for each; without a WORD it runs all of them. This is
#                 for the program that runs all tests, see tests/runs.list
#   look WORD..   runs a few tests and prints all that is known of each; what
#                 was made of them stays in MADE/ghc-tests/out
#   report        says what stops how many tests, by the last run of each
#   faults        plants faults in the console; each has to be noticed
#   fetch         gets GHC's tests from GHC's GitLab, about 190 MB, of the
#                 release that list.tsv is for. They go into SOURCES, by
#                 default MADE/ghc-tests/src; none of them is in this
#                 repository
#
# A WORD is explained in measure.py. Needs GHC_TREE, and MADE with what the
# kit's make.sh made; CPUS, MEMORY and SLOW are as for checked/on.
here=$(cd "$(dirname "$0")" && pwd); export MADE="${MADE:?}" GHC_TREE="${GHC_TREE:?}"; w=$MADE/ghc-tests; export SOURCES="${SOURCES:-$w/src}"; mkdir -p "$w"; what=$1; [ $# = 0 ] || shift
# the commit of the tag ghc-9.14.2-release
release=$(sed -n 's/^# GHC	//p' "$here/list.tsv"); commit=4639fd4387874d24e236db0ed3ed9e8642455677
clone() { # ADDRESS COMMIT FOLDER PATH.. ; fetches these paths of one commit
  a=$1 c=$2 d=$3; shift 3; rm -rf "$d"; git init -q "$d" && git -C "$d" remote add origin "$a" && git -C "$d" config extensions.partialClone origin && git -C "$d" sparse-checkout set --no-cone "$@" &&
  git -C "$d" fetch -q --depth 1 --filter=blob:none origin "$c" && git -C "$d" -c advice.detachedHead=false checkout -q FETCH_HEAD; }
fetched() { [ "$(cat "$SOURCES/fetched" 2> /dev/null)" = "$commit" ]; }
# checked before anything is made: the names in the list, and what it says about
# each, are those of one release
ours() {
  v=$("$GHC_TREE/_build/stage1/bin/ghc" --numeric-version) || exit 1; [ "$v" = "$release" ] || { echo "STOP: the list of the tests is for GHC $release, and this is $v, so nothing is run"; exit 1; }; }
end="ghc-tests: all requested tests have been run"
prepared() { python3 -I "$here/measure.py" prepare; }
case $what in
fetch)
  [ "$("$GHC_TREE/_build/stage1/bin/ghc" --numeric-version)" = "$release" ] || { echo "the list is for GHC $release: there is nothing to fetch for another version"; exit; }
  fetched && exit; g=https://gitlab.haskell.org/ghc
  clone $g/ghc.git $commit "$SOURCES" /testsuite/tests/ /testsuite/driver/ /testsuite/config/ /testsuite/LICENSE /LICENSE '/libraries/*/tests/' || exit 1
  for l in array stm; do clone $g/packages/$l.git "$(git -C "$SOURCES" rev-parse "HEAD:libraries/$l")" "$SOURCES/libraries/$l" /tests/ /testsuite/ /LICENSE || exit 1; done
  echo $commit > "$SOURCES/fetched";;
suite)
  ours
  # so that no test counts as wrong because of this
  fetched || export MISSING="GHC's tests are missing: \`ghc-tests/make.sh fetch\` fetches them"
  prepared || exit 1; export TAKEN="$w/taken"; rm -rf "$TAKEN"; mkdir "$TAKEN"
  for c in $(echo "${CPUS:-0}" | tr , ' '); do { CPUS=$c python3 -I "$here/measure.py" rows "$@" && : > "$TAKEN/$c.ended"; } > "$TAKEN/$c.rows" 2> "$TAKEN/$c.log" & done; wait
  for c in $(echo "${CPUS:-0}" | tr , ' '); do cat "$TAKEN/$c.log" "$TAKEN/$c.rows"; done
  for c in $(echo "${CPUS:-0}" | tr , ' '); do [ -e "$TAKEN/$c.ended" ] || { echo "STOP: ghc-tests/make.sh: the run on the CPU $c died"; exit 1; }; done
  echo "$end";;
look) prepared && python3 -I "$here/measure.py" look "$@";;
report) python3 -I "$here/measure.py" report;;
faults) ours; python3 -I "$here/faults.py";;
*) sed -n 2,17p "$0"; exit 2;;
esac
