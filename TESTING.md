# How Prattle is tested by itself, here and on GitHub

One program runs all tests, from lists, and keeps a list of when each last passed and last failed. One script installs everything that the tests need on a machine that has none of it, and GitHub's workflow calls that script. The commands below need the variables that the README gives under *To use the scripts by hand*; if `ci/run.sh` installed cabal, write `cabal-3.18.2.0` for `cabal`.

```
cabal test                                                  # all tests, for hours
cabal run prattle-tests -- smoke                            # a tier: smoke, ci or full
cabal run prattle-tests -- check proof.tree                 # a kind, or one test by its exact name
cabal run prattle-tests -- loop.Board                       # a part of a name, up to a dot
cabal run prattle-tests -- check -p Lists --hide-successes  # the options of tasty come last; its patterns match anywhere in a name, so names in front of them are safer
cabal run prattle-tests -- show                             # how the tables of results stand, and what fails though it is not expected to; with names: their last pass and failure
cabal run prattle-tests -- expect 9.14.2 nofib              # marks failures over GHC 9.14.2 as expected, those of a kind or of one test
cabal run prattle-tests -- record FOLDER/9.14.2/check.tsv   # joins a table from elsewhere, of GitHub or of another branch
```

## One program

**`cabal test` runs everything, with one Haskell program that uses `tasty`, and `tasty-quickcheck` for properties.** Packages that do not come with GHC: `tasty`, `tasty-quickcheck`, and what these two need, QuickCheck among them. The program is `tests/Main.hs`; its pure parts are in `tests/pure/`: `Ledger.hs`, the list of results, and `Output.hs`, which parses the output of the scripts; `tests/Laws.hs` has their properties.

The program reads these environment variables, like `make.sh`: `GHC_TREE`, `RATTLE_TREE`, `ANTT`, `MADE`, `CPUS`, `MEMORY`. In addition, with `MAKE=no` the program does not run `make.sh` first, but only uses it to check whether something needs to be made; if so, only the tests of `law` have a verdict, and `make.kit` if only the trees need to be made. Every time limit is multiplied by `SLOW`, by default 1: set `SLOW=3` on a slow machine. Without it a command has 30 minutes, planted faults 150, a run that gives many verdicts 300, and `make.sh` 180 for the kit and as many for the trees; the scripts have shorter limits inside, such as 20 minutes for a proof.

| Kind | What | Source of its tests |
|---|---|---|
| `make` | `make.sh`: `kit`, all but the trees, without which only `law` is tested, and `trees` | |
| `law` | QuickCheck properties of the pure modules in `tests/pure/` | `tests/Laws.hs` |
| `check` | the machine against GHC, the linker, the printer, plain functions against GHC | `checked/checks.list` |
| `proof` | the programs and the modules of properties with proofs, by AnTT without its cache and by its second kernel | `checked/proofs.list` |
| `loop` | functions that are translated to AnTT and back to Haskell without a proof | `tests/runs.list` |
| `nofib` | functions of nofib: whether the kit accepts them; and its programs: whether GHC does | `tests/runs.list` |
| `property`, `property-theorem` | properties of the programs: what QuickCheck reports for each, and whether AnTT has a proof of it | `tests/runs.list`, `checked/properties/` |
| `wrong` | wrong versions of the programs: whether a property notices each | `tests/runs.list`, `checked/properties/wrong/` |
| `changed` | functions that the properties name, each changed at a few small inputs: whether a property refuses every such change | `tests/runs.list`, `checked/properties/` |
| `fault` | planted faults: whether each is noticed | `tests/faults.list` |

**There are three tiers,** each with all tests of the one before it. `tests/tiers.list` says which tests are in them; what it does not name is in `full` only. At present `ci` names every kind, so `full` has no more.

| Tier | What for | Its limit |
|---|---|---|
| `smoke` | to see at once whether something is broken; it has something of each kind | a minute or two, after a finished `make.sh` |
| `ci` | what runs at each push | the limits of GitHub's machines, below |
| `full` | everything | none |

- **The tests are data.** A new test is a line in a list, and a new program with proofs is a test at once.
- **A command** passes if it ends without an error and in time, its output contains the words from its line in the list, and nowhere says that something is wrong or different. So a command that prints nothing fails. A line without words is refused, and so is a list that contains a name twice.
- **A run that gives many verdicts** is a line in `tests/runs.list`, with the words that it prints at the very end. Each verdict is a test. Without these words there is no verdict at all, whatever was printed before: its tests are then red, and the list keeps what it had. A new run has to print a line `KIND NAME passed|failed WHY` for each test, separated by tabs, where KIND is the name of the run, or that name followed by `-` and more. `none` instead of `failed` means that a limit was reached, and a fifth field `expected: REASON` that the script expects the failure. A run gets the requested tests as arguments, for each the part of its name before the first dot; without arguments it runs all.
- **CPUs and memory:** a command gets one of `CPUS`, a run with many verdicts all of them, and each process the memory limit of `checked/on`. If a command runs out of time, or the program is stopped, the command is killed together with everything that it started; for this purpose it runs in a separate session. Two runs cannot use the same `MADE`; the second one reports this and stops. The program also stops at once if a CPU of `CPUS` does not exist.

## The list of results

`tests/GHC/KIND.tsv` has a line for each test: its last pass and its last failure, each with time and version; why it is expected to fail, if it is, or under which condition it passes, if there is one; and what was reported about the last failure, if that is different. The program writes it at the end of a run. The version is the last commit of this repository that changed the kit, not counting the tables, with a `+` if there were further changes; times are in UTC. In the tables that are committed here the version is a commit of the repository in which we work, from which this one is copied, so it cannot be looked up here. In the reported texts, words such as `MADE` and `GHC_TREE` replace the folders. GHC is the version in `GHC_TREE`, since two versions differ in what passes. For a GHC without a table the first run writes one: the tables for 9.14.2 are in the repository, and those for 9.12.5 come from the first run on GitHub; until they are entered with `record` and committed, each run there is a first one and reports nothing as lost. Failures in a first run of `loop` and `nofib` are expected, since nothing can be lost there yet, except for a function that is `different`, and the run reports how many failures it has accepted in this way: `tests/tiers.list` names these two kinds. After a run of only some of the tests, this applies only to the programs that the table does not contain, until all tests have run. For the other kinds, only those failures are expected whose reason has been written down before, as the next paragraphs explain.

**The words in the tables.** In `nofib.tsv` the reasons for a function are written as STEP|GROUP|DETAIL, separated by `; `, first its own and then those of the functions that it calls. The step is the one that would refuse it: `plugin`, which prints the Core; `linker`, which looks for each name; `type`, for the type of an argument or of a result; `library`, for a loop of GHC's library that has no hand file, or that is used at two types, though Prattle does support the second; `ring`, for functions or local loops that call each other or are passed on in a way that is not supported yet; `end`, for a function that does not terminate. `PROGRAM.printed` says whether GHC compiles the program and the plugin prints it. In `loop.tsv` a function is `weaker` or `different`, or `refused:` with the step: `start`, where the program is printed and linked; `plan`, the list of what the function needs; `clause`, where the machine runs and AnTT checks the clause; `printer`, from AnTT back to Haskell; `GHC`, which compiles what was printed. In both tables the line `run` says whether the run finished. From the output the table has the first line that says what is wrong, or else the last one, up to 100 characters.

**A `*` stands for the last run of all tests of the table,** whose time and version are in the first line. So a run with the same results as the previous one changes one line of the file and not five thousand, and the date of the last pass is still there. A run of only some of the tests writes its time in their lines.

**A run is red, that is, it ends with an error, if a test fails that is not expected to, or if a test has no verdict,** because its run did not finish or `make.sh` stopped before the trees. This is decided by the results of the run, not by the table: another run may have put a later pass there. This rule applies to a new test as well as to one that passed before, which is then called *lost*. The test stays red until it passes or its failure is marked as expected: a run that only compared with the previous one would be green the second time.

- **A known failure** has a line in `tests/expected.tsv`, written by hand: the test, the version of GHC or `*`, and the reason. The line also applies where there is no table yet, and only as long as it is there. The table does not repeat the reason. A script that has such reasons in its data prints them with its verdicts.
- **A function of `loop` that is `different`,** for which GHC and AnTT have different values, is red whatever mark it has, and is never marked: the kind exists to find such functions.
- **`expect` can mark thousands of failures,** in the tables: for each it uses what was reported as the reason. A test that has passed before has to be named in full; the name of its kind does not mark it, since a loss would otherwise be overlooked among the others.
- **An expected failure is green,** and is shown as one. If such a test passes, that is green too, and the run names it at its end; its mark in the table is removed, and you have to delete its line in `tests/expected.tsv` by hand.
- **A proof under a condition,** that is, a theorem with a premise that nothing in its tree proves, passes, but is shown as *OK, under a condition*, and the table has the condition. Its script reports the condition in a line with `CONDITIONAL: `; for a proof the condition comes from the word `conditional` in `checked/proofs.list`, or from `NO CASE` in `checked/cases.list`: then no arguments have been found for which all premises of the theorem hold at once.
- **A test that has been removed from its list,** or whose run has been removed from `tests/runs.list` or does not report it, has no verdict, so the run is red. If you removed the test on purpose, remove its lines from the tables too, and add a line for it to `tests/left-out.tsv`.

**`tests/left-out.tsv` has the tests that were tried and are not in the suite,** each with where it was and the reason. A test is left out only for a good reason, such as that another test covers it, which is then named. It has no line yet.

A table is changed by one program at a time, and the new text replaces the old one in one step, so if a run is killed, the old table remains. If two branches have both changed a table, take one version and `record` the other one: for each test the later pass and the later failure are kept.

## On GitHub, and on any other machine

**`ci/run.sh TIER` does all of it.** It fetches what the tests need from outside, at the versions that it names: the sources of GHC, nofib, Rattle at the commit in `revisions`, and the Rust that Rattle names, with which it builds AnTT and its second kernel, `antt-core`. That build needs more than 4 GiB of memory for a process, and AnTT's README requires 9 GiB; on GitHub's machine, with 4 CPUs and 16 GB, it took 12 minutes. GHC is the one that `HC` names, with `CABAL` for cabal, and has to be 9.14.2 or 9.12.5; without them the script installs both. Then it runs the program. Everything goes into `ci/work`, which can be deleted, except the tables of results and what git ignores.

- **On GitHub** the tier `ci` runs with both releases at each push, and once a week using nothing from earlier runs except the compiled packages from Hackage. Each tier can also be started by hand on its page.
- **The workflow is made by `haskell-ci`,** from the cabal file, `cabal.haskell-ci` and `.github/haskell-ci.patch`; `haskell-ci regenerate` generates it again, and it is never edited by hand. The patch adds the job for GHC 9.12.5, which `haskell-ci` does not support yet, when the workflow runs, the caches, and the results as files to download. `haskell-ci` tests the package as it would be published, which has only the test program and not the kit; so the patch calls `ci/run.sh` in the repository instead.
- **What is kept from one run to the next:** Rattle and AnTT, until a version changes, and GHC's sources and what `make.sh` made, of which it rebuilds what has changed. All this is kept even if a test fails.
- **The results of a run on GitHub** are under `results` on its page: the tables, and the output of the tests, as far as the run got. `record` enters the tables here. Do not enter those of a pull request: their version is a commit that GitHub made for that run.
- **The limits,** as GitHub's documentation gave them on 2026-12-24, for a public repository: [4 processors, 16 GB of memory and 14 GB of disk](https://docs.github.com/en/actions/reference/runners/github-hosted-runners); [6 hours for a job and 10 GB for the caches of a repository](https://docs.github.com/en/actions/reference/limits); [a cache is deleted 7 days after its last use](https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching). A process of AnTT may need 4 GiB. After all tests the folder that `MADE` names has 6 GB on our machine; the sources and the compilers come on top of that, but not the build of AnTT, whose folder is removed before `make.sh` runs. On two CPUs of our machine `make.sh` takes 72 minutes when it makes all trees, and the tests of the tier `ci` after it 135 minutes. Neither has been measured on GitHub's machine.
