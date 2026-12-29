# How Prattle is tested, here and on GitHub

One program runs all tests, from lists, and keeps a list of when each last passed and last failed. One script brings everything that the tests need to a machine that has none of it, and GitHub's workflow calls that script. Only `rattle/` has separate tests, which need Rattle's compiler: `rattle/prove.sh`, `rattle/faults.sh` and `rattle/test.sh`, see [its page](rattle/README.md).

| You want to | Go to |
|---|---|
| run tests | [Commands](#commands) |
| know what belongs to a kind of test, or to a tier | [The kinds of tests](#the-kinds-of-tests), [The tiers](#the-tiers) |
| know why something did not run | [What has passed is not run again](#what-has-passed-is-not-run-again) |
| add a test | [How a test passes](#how-a-test-passes); for a Haskell file, [To add a row](#to-add-a-row) |
| read a table of results, or mark a failure as expected | [The tables of results](#the-tables-of-results), [Red, green and expected](#red-green-and-expected) |
| work with GitHub's runs | [On GitHub, and on any other machine](#on-github-and-on-any-other-machine) |

[DEVELOPING.md](DEVELOPING.md#what-each-test-is-for) says what each test checks, and [what to run after a change](DEVELOPING.md#what-to-run-after-a-change).

## Commands

The commands need the variables that METHOD.md gives under [*To use the scripts by hand*](checked/METHOD.md#to-use-the-scripts-by-hand). If `ci/run.sh` installed cabal, write `cabal-3.18.2.0` for `cabal`.

```
cabal test                                                  # all tests, for hours
cabal run prattle-tests -- smoke                            # a tier: smoke, ci or full
cabal run prattle-tests -- check proof.Tree                 # a kind, or one test by its exact name
cabal run prattle-tests -- again check                      # also what has passed and of which nothing has changed since
cabal run prattle-tests -- loop.Board take.tests/           # a part of a name, up to a dot or a slash
cabal run prattle-tests -- check -p Lists --hide-successes  # the options of tasty come last; its patterns match anywhere in a name, so names in front of them are safer
cabal run prattle-tests -- show                             # how the tables of results stand, and what fails though it is not expected to; with names: their last pass and failure
cabal run prattle-tests -- expect 9.14.2 nofib              # marks failures over GHC 9.14.2 as expected, those of a kind or of one test
cabal run prattle-tests -- record FOLDER/9.14.2/check.tsv   # joins a table from elsewhere, of GitHub or of another branch
cabal run prattle-tests -- first take                       # the first run of a step of the matrix over a GHC: it writes the table, and marks what is refused for a reason that is known
cabal run prattle-tests -- codes                            # the rows of the matrix, and what is wrong with their list
cabal run prattle-tests -- matrix                           # the map of the matrix, with its holes; with names of rows: each of their cells
```

### The environment

- **As for `make.sh`:** `GHC_TREE`, `RATTLE_TREE`, `ANTT`, `ANTT_CORE`, `MADE`, `CPUS`, `MEMORY`. [DEVELOPING.md](DEVELOPING.md#before-you-start) says what each of them is and what its default is.
- **`MAKE=no`:** the program does not run `make.sh` first, but only checks with it whether there is something to make. If so, no test has a verdict except those of `law` and `matrix`, and `make.kit` if only the trees are to be made.
- **`SLOW`,** by default 1: every time limit is multiplied by it. Use `SLOW=3` on a slow machine.
- **What is removed:** the variables that the scripts have for manual use, such as `COUNT`, `SEED`, `CHECKING`, `HARNESS` and `KIT`, and the options of tasty, such as `TASTY_PATTERN`, except for `TASTY_NUM_THREADS`. The program reports this.

### Limits

| What | Minutes |
|---|---|
| a command | 30 |
| a step of the matrix, for each row | 90 |
| planted faults | 150 |
| a run that gives many verdicts | 300 |
| `make.sh`, for the kit, and the same again for the trees | 180 |

The scripts have shorter limits inside, such as 20 minutes for a proof.

- **CPUs and memory:** a command gets one of `CPUS`, a run with many verdicts all of them, and each process the memory limit of `checked/on`.
- **The program stops at once** if a CPU of `CPUS` does not exist, or if `MEMORY` is below 3145728 or above what the shell allows a process.
- **If a command is out of time,** or the program is stopped, the command is killed with everything that it started; for this purpose it runs in a separate session.
- **Two runs cannot use the same `MADE`;** the second one reports this and stops.

## The test program

It is written in Haskell, with `tasty`, and `tasty-quickcheck` for properties. Packages that do not come with GHC: `tasty`, `tasty-quickcheck`, and what these two need, QuickCheck among them.

| File | What is in it |
|---|---|
| `tests/Main.hs` | the program |
| `tests/pure/Ledger.hs` | the list of results |
| `tests/pure/Output.hs` | a parser for the output of the scripts |
| `tests/pure/Matrix.hs` | the rows, the steps and the kinds of refusals |
| `tests/pure/Trace.hs`, `Once.hs` | what a command has used and whether it has to run again; `tests/Leave.hs` uses them |
| `tests/Laws.hs`, `tests/TraceLaws.hs` | the properties of these pure modules |

### The kinds of tests

| Kind | What | Source of its tests |
|---|---|---|
| `make` | `make.sh`: `kit`, everything except the trees, without which only `law` and `matrix` are tested, and `trees` | |
| `law` | QuickCheck properties of the pure modules in `tests/pure/` and of the linker, `trusted/Link.hs` | `tests/Laws.hs`, `tests/LinkerLaws.hs` |
| `matrix` | [the matrix](#the-matrix) itself: `codes`, whether each Haskell file is a row or has a reason why not; `holes`, whether each cell that needs something written by hand has a line with the reason; `contradictions`, whether two steps report about one function what cannot both be right, by the tables from before the run | `tests/codes.list`, `tests/holes.tsv` |
| `take`, `run`, `proof`, `ok`, `property`, `wrong`, `allowed`, `changed` | the steps of the matrix; see [What each step checks](#what-each-step-checks) | `tests/steps.list`, `tests/codes.list`, and what has to be written for each step |
| `check` | the machine against GHC, the linker, the printer, also against a second one, plain functions against GHC, old proofs, and by git's history whether a spec came before its program | `checked/checks.list` |
| `loop` | functions that are translated to AnTT and back to Haskell without a proof | `tests/runs.list` |
| `taken` | programs that the kit refused when they were entered: whether it accepts them now. A refusal is expected; `taken.words` checks that each has the words of its line | `tests/runs.list`, `tests/taken.list` |
| `nofib` | functions of nofib: whether the kit accepts them; and its programs: whether GHC does | `tests/runs.list` |
| `examples`, `scenario-property`, `scenario-wrong`, `own` | ten everyday programs, written from a customer's wish; see [below](#the-ten-everyday-programs) | `tests/runs.list`, `scenarios/` |
| `liquid-property`, `liquid-program`, `liquid-planted`, `liquid-statement` | [the examples of Liquid Haskell](#the-examples-of-liquid-haskell) | `tests/runs.list`, `liquid/list.tsv`, `liquid/planted.tsv`, `liquid/by-hand/` |
| `ghc-tests` | programs of GHC's testsuite, run on the machine: whether each writes what GHC's file says; see [its page](ghc-tests/README.md) | `tests/runs.list`, `ghc-tests/list.tsv` |
| `fault` | planted faults: whether each is detected; `fault.loop` only checks whether the text that each of its faults replaces is still there | `tests/faults.list` |

### The ten everyday programs

- `examples`: does each program give the right results for the examples of the wish?
- `scenario-property`: does it have the properties that the customer wrote without seeing a program?
- `scenario-wrong`: is each wrong version rejected by the property that has to reject it?
- `own`: can each property fail at all, and what do the properties leave open?
  1. It replaces the result of a program at inputs that a property visits. A property that rejects none of 20 or more other results fails; if fewer were tried, that is too few to decide.
  2. It changes the program everywhere by simple rules, such as *each text in small letters*. A change that has all the properties is a failure, unless `scenarios/free.list` says why it is allowed: the customer leaves it free, or only rare inputs show it.

### The tiers

Each tier has all tests of the one before it. `tests/tiers.list` says which tests are in them; a test that it does not name is only in `full`.

| Tier | What for | Its limit |
|---|---|---|
| `smoke` | to see quickly whether something is broken; it has something of most kinds | a minute on two CPUs, after a finished `make.sh` |
| `ci` | what runs at each push | the limits of GitHub's machines, below |
| `full` | everything | none |

**What `ci` has:** every kind except `taken`, `ghc-tests` and those of Liquid Haskell, of which it has a sample. A line `full WORD` takes something out of it, at present:

- in the steps `take` and `run`, the programs of nofib, most of the examples from the documentation of GHC's library, and most of the longer test programs. For nofib, the kind `nofib` already checks in `ci` what the first step would, and the second takes hours;
- some checks and planted faults of a minute or more.

### How a test passes

The tests are data. A new test is a line in a list, and a new program with proofs is a test when it has its line in `checked/proofs.list`.

**A command** passes if all of this holds:

- it ends without an error and in time;
- its output has the words of its line in the list, so a command that prints nothing fails;
- no line of the output counts something that is wrong or begins with `DIFFERENT`.

A line without words is refused, and so is a list that has a name twice.

**A run that gives many verdicts** is a line in `tests/runs.list`, with words that it prints only when it is complete. Each verdict is a test.

- Without these words there is no verdict at all, whatever was printed before: its tests are then red, and the list keeps what it had.
- A new run prints a line `KIND NAME passed|failed WHY` for each test, with tabs between, KIND being the name of the run, or that and `-` and more. `none` instead of `failed` says that a limit was reached, and a fifth field `expected: REASON` that the script expects the failure.
- A run gets as arguments the tests that are wanted, for each the part before the first dot of its name; without arguments it runs all. The runs that `tests/each.list` names are started once for each program.

## What has passed is not run again

**A command runs again only if something that it used has changed.** It runs under `strace`, and its record is in `MADE/passed/of/`. So the inputs of a command need not be listed by hand, and a new environment variable makes everything run, unless it is of a kind that the program leaves out. The record has:

- the hash of each file that it has opened or checked for, the names in each folder that it has listed, and what it has looked for and not found;
- its arguments, the variables, how it ended, and all files that it has left.

It leaves out:

- the clock, the network, `/proc` and `/dev`;
- variables of the terminal, the desktop and the network, by the list `heeded` in `Once.hs`;
- what the test program itself writes, `MADE/said/`, `MADE/passed/` and `MADE/tests.lock`, and `~/.claude/`, where the tool with which this is written has its files;
- AnTT's cache of the modules that it has checked, each folder `cache` or `cache-shown` in `MADE` and the one in the home folder: AnTT uses an entry for a module only if the hash of its text is the same.

| File | What is in it |
|---|---|
| `MADE/said/` | what each command printed; it is evaluated again by the current lists and marks |
| `MADE/passed/ran` | the commands that ran, the seconds, and why, with `NO RECORD` where the next run will run it again, since one of its verdicts was red or something else wrote into its files meanwhile |
| `MADE/passed/stays` | what was not deleted, and why |

The end of a run says how many commands were left out. If nothing has changed, `ci` takes a few minutes. After a run for which all trees were made again it takes longer once, since checks add their cases to modules that others use.

- **What always runs:** a test that is red, or that reached a limit or had no verdict where no mark says that this is expected, and `fault.once`, the test of this mechanism, which uses strace itself and so cannot run under it. An expected failure is left out like a pass, also one at a limit. With `again` everything that is named runs. `make.sh` has separate stamps.
- **Another command of the same run can change what one that was left out had used.** So the records of all that were left out are checked once more when all commands have ended. If a record no longer holds, its test has no verdict and the run is red; the same command runs it again.
- **A verdict that depends on time can be different the next time,** since a call counts only if GHC has its value in some milliseconds, and `changed` tries as many versions as it has time for. The pass stands anyway.
- **The records are for one machine, one `MADE` and one copy of the kit,** and no table has them. If two copies use the same `MADE` alternately, everything runs again each time. Without a working `strace`, as on GitHub, everything runs, and the program reports this.
- **`tests/goes.list` names what is deleted of a command that has passed:** only what this command has left and, by the records, no other one has used. If a new command looks for something that was deleted it has no verdict, and the command that had left it runs again whenever it is requested.

## The matrix

**Each Haskell file is a row, each step a column, and a cell is one name of the file in one step.** So a new file automatically goes through each step of its group, that is, of the rows whose names begin alike, as with `props/`.

| List | What is in it |
|---|---|
| `tests/codes.list` | the rows, and for each file that is not a row the reason |
| `tests/steps.list` | the steps, each with its command; and what is excluded for a group |
| `tests/holes.tsv` | the number of the holes, a mark of their names, which is a short hash, and the reason |
| `tests/refusals.list` | the kinds of refusals that are expected |
| `tests/outside.tsv` | for the step `ok`, the number of the calls that are outside for a reason |
| `tests/plants.tsv` | a planted fault for a step |

A step is excluded only for a whole group, with the reason:

- a property is not a program;
- no specs are written for nofib here;
- an example from the documentation of GHC's library has no purpose except its value;
- for the ten programs of `scenarios/` no step is made yet, so separate kinds test them.

### What each step checks

| Step | What it checks for a cell | What has to be written for it |
|---|---|---|
| `take` | Does the kit accept the function: print it, link it, and have everything that its proof needs? And does GHC compile a program of nofib? | nothing |
| `run` | Does the machine give the value that GHC gives, by name and with sharing, at calls generated at random from the types? | more calls, in `checked/inputs/ROW.NAME` |
| `proof` | Does AnTT accept the theorem without its cache, and its second kernel too? | hand files, and the line in `checked/proofs.list` |
| `ok` | Is the condition of the theorem as wide as it should be? AnTT accepts one that is too narrow. So each call of `run` at which GHC has a value has to satisfy it; calls with something undefined, or with a generated function, are not checked | in `tests/outside.tsv` the number of the calls that are outside for a reason |
| `property` | Does QuickCheck find no counterexample? | `checked/properties/NAMEProps.hs` |
| `wrong` | Is each wrong version of the program rejected by some property? | `checked/properties/wrong/NAME.txt` |
| `allowed` | Is each version that gives different results and is also right accepted by every property? A property that rejects it insists on a detail of the program | `checked/properties/allowed/NAME.txt` |
| `changed` | Is the function, changed at one to three small inputs, rejected by some property, and is there a reason if the properties reject every change? A function that no property names is not tried | in the module of properties `-- free up to NUMBER:`, or `-- fixed:`, which says why there is one right answer |

`loop`, `back` and `wrong-inputs` are in the list of the steps and not made yet. The kind `loop` checks what the first of them will.

### The verdict of a cell

- **What a command prints.** It gets a row, prints a line `STEP ROW.NAME passed|failed|none WHY` for each cell and at its end how many there were. A cell about which it prints nothing is red, as is a name that is not a cell. Only a field of a record, for which GHC generates a function, is silently left out.
- **How many values were compared.** Where values are compared a pass has their number, and the step has the least number with which a cell passes, or the word `all` where there are no more.
- **Where GHC and the machine both throw** no value is compared, so a function without a value at any call fails. That is a separate kind in `tests/refusals.list`, and its mark says so. If one of the two gives a value there one day, it is red.
- **A generated call has a limit of milliseconds.** A call that takes GHC longer does not count, so on a busy machine a function can have fewer. The verdict says how many calls finish in time with only one of `-O0` and `-O1`. `SLOW` makes the limit longer, and calls that were generated under a shorter one are then generated again.
- **A refusal that is expected belongs to a kind** in `tests/refusals.list`.
  - A cell whose refusal changes to another kind is red, and so is a refusal of no kind, until you name the cell in `expect`.
  - Where a failure reports several things, each of them needs a kind, and a value different from GHC's is red whatever else is reported.
  - The tables have the kinds in braces, before the message.

### Holes and specs

- **What needs a person is a hole until it has been written,** such as a theorem, a property or a wrong version. The test `matrix.holes` is red where there are others than in `tests/holes.tsv`.
- **A row says where its spec comes from.** The steps do not depend on it.
  - `program`: nothing has been written beyond the program.
  - `customer`: the author of the spec had not seen the code.
  - `hardening`: the author could see the code.

### To add a row

1. Put the file into a folder that `tests/codes.list` has, such as `checked/programs/`, and raise the number in its line, or write a line for it. `cabal run prattle-tests -- codes` says what is wrong with the list.
2. Run the steps over it: `take.ROW run.ROW ok proof property wrong allowed changed`, each with the name of the row.
3. Read the refusals, and mark those of a known kind by `expect GHC take.ROW`.
4. `matrix.holes` is red until `tests/holes.tsv` has the new number and mark of each kind of hole, which the test prints, and the reason.

### The order of the steps

- **`run` needs what `take` leaves, and `ok` the calls of `run`,** so if you name one of them the steps before it run as well. If the step before crashes, the one after it has no verdict, and says why. The check `reached` waits for all rows of `run` that are named with it.
- **Over a GHC without tables** `first take` comes first, and `first run` after it, since the names of a program of nofib are known only from the table of `take`. After any other first run of a step its failures are red until `expect GHC STEP` marks those of a known kind.
- **A new step comes with a planted fault** in `tests/plants.tsv` that it detects and no other step does; of the older ones `ok`, `wrong` and `allowed` have one.

## The examples of Liquid Haskell

[Liquid Haskell](https://github.com/ucsd-progsys/liquidhaskell) proves claims that are written into the types of a Haskell program. `liquid/` takes such programs from public repositories and turns each into a plain module and a property in Prattle's form, by rule, when the tests are run.

- **`liquid/list.tsv`** names the examples: each function or theorem with a handwritten signature, and, as wrong ones, what Liquid Haskell has to reject.
- **`liquid/originals/`** has the original texts, but for two repositories without a license only the hashes. `liquid/make.sh fetch`, which `ci/run.sh full` calls, fetches these two into the folder that `CLONES` names, by default `clones` in `MADE`. Without them their examples are red, with this reason.
- **`liquid/packages/`** names packages that some examples import and that do not come with GHC. `fetch` builds them with cabal. `ansi-wl-pprint` is not among them: the two modules that import it, `Parse` and `Repl` of stitch-lh, need an older `mtl` too, and GHC rejects them with it as well.

| Kind | What it checks for an example |
|---|---|
| `liquid-property` | Does QuickCheck on GHC pass the property of a right example, and refute that of a wrong one? A wrong module without a name, `*`, passes if one of its functions is refuted |
| `liquid-program` | Does the kit accept the program, and does the machine give what GHC gives, on small arguments? |
| `liquid-statement` | The same as the first for the few properties that had to be written by hand |
| `liquid-planted` | Is a known fault of the converter still repaired, by an example that shows it, and is a wrong version of a right program refuted? |

**A name** is `liquid-property.REPOSITORY/FILE:NAME`. An argument on the command line goes up to the first dot, or ends in a slash: `liquid-property.liquidhaskell/tests/pos/BST000`, or `liquid-property.liquidhaskell/tests/ple/pos/`.

**Many fail, and are marked with the message of the converter:**

| Message | Meaning |
|---|---|
| `not converted: ..` | names the form for which there is no rule |
| `idle` | the tests seldom satisfied the premise, or an argument had no fields in nearly all of them |
| `false for GHC's own numbers` | a sum wraps around |
| `beyond the signature` | the program stops on purpose or does not terminate where the signature says nothing about it |

A failure `different` is never marked: there the machine has a different value from GHC, or the script that compares them has stopped.

**A pass can have a remark:**

- `ours: ..`: what the property claims beyond the signature.
- `it relies on ..`: what Liquid Haskell takes on trust there.
- A condition, which the table keeps:
  - `with numbers up to 6 only` and `at small values only`: with larger ones the tests were too slow, or seldom satisfied the premise, so a fault that only larger ones show is not detected. That is so for 319 of the 1,945 right examples that pass.
  - `no function of the program is in what was run`: the machine ran the property, but nothing of the program itself. That is so for 26 of the 1,784 programs that pass.

**No test shows that a property says what the signature says.** On 2026-12-25 language models that had not seen the converter compared 540 of the properties, which a script had sampled, with their signatures. They found four faults, three of which no remark beside the property showed. The causes have been fixed.

**In the tier `ci`** are all statements, the planted cases, and one module of each folder of examples, with right and wrong ones taken separately.

- It is the one with the smallest hash of its address among those that have at most ten examples, need nothing that `fetch` gets, and are not in the short list of slow ones in `liquid/sample.py`.
- `python3 liquid/sample.py write` puts these lines into `tests/tiers.list`.
- Two planted cases need what `fetch` gets, and are in `full` only.

**Time:** all examples took six hours of one CPU on 2026-12-27, in nine parts of which several ran at once, with 3,200 MiB for a process; the liquid part of the tier `ci` took 14 to 20 minutes.

## The tables of results

`tests/GHC/KIND.tsv` has a line for each test. GHC is the version in `GHC_TREE`, since two versions differ in what passes. The program writes the table at the end of a run. A line has:

1. the last pass and the last failure, each with time, in UTC, and version;
2. why the test is expected to fail, if it is, or under which condition it passes, if there is one;
3. the message of the last failure, if that is something else. Words such as `MADE` and `GHC_TREE` replace the names of folders.

**The version** is the last commit of this repository that changed the kit, the tables not counted, with a `+` if there were changes on top of it. In the tables that are committed here it is a commit of the repository in which Prattle is developed, from which this one is copied, so it cannot be looked up here.

**A `*` stands for the last run of all tests of the table,** whose time and version are in the first line. So a run with the same results as the one before it changes one line of the file and not five thousand, and the date of the last pass is still there. If a later run of all tests left some out, the first line has its time too, and a `*` says that it found nothing else. A run of some of the tests writes its time in their lines.

**What the repository has:** tables for 9.14.2, and for 9.12.5. For 9.12.5 some are missing: nofib in the step `take`, the kinds `taken` and `ghc-tests`, and those examples of Liquid Haskell that are not in the tier `ci`. For nofib in the step `run` there is no result yet in either.

**Two writers.** A table is changed by one program at a time, and the new text replaces the old one in one step, so a run that is killed leaves the old table. If two branches have both changed a table, take one of them and `record` the other one: for each test the later pass and the later failure stay.

### The words in the tables

**In `nofib.tsv`** a function has its reasons as STEP|GROUP|DETAIL, with `; ` between them, first the direct ones and then those of the functions that it calls. `PROGRAM.printed` says whether GHC compiles the program and the plugin prints it. The step is the one that would refuse it:

| Step | What it is |
|---|---|
| `plugin` | prints the Core |
| `linker` | looks for each name |
| `type` | for the type of an argument or of a result |
| `library` | for a loop of GHC's library that has no hand file, or that is used at a type that has no code |
| `ring` | for functions or local loops that call each other or are passed on in a way that is not supported yet |
| `end` | for a function that does not terminate |

**In `loop.tsv`** a function is `weaker` or `different`, or `refused:` with the step:

| Step | What it is |
|---|---|
| `start` | the program is printed and linked |
| `plan` | the list of what the function needs |
| `clause` | the machine runs and AnTT checks the clause |
| `printer` | from AnTT back to Haskell |
| `GHC` | compiles what was printed |

In both the line `run` says whether the run was complete. Of the output the table has the first line that says what is wrong, or else the last one, up to 100 characters.

## Red, green and expected

**A run is red, that is, it ends with an error, if a test fails that is not expected to, or if a test has no verdict,** because its run was not complete or `make.sh` stopped before the trees.

- The results of the run decide, and not the table: another run may have put a later pass there.
- This applies to a new test as to one that passed before, which is then called *lost*. It stays red until the test passes or its failure is declared expected: a run that only compared with the one before it would be green the second time.
- **An expected failure is green,** and is shown as one. If such a test passes, that is green too, and the run names it at its end; its mark in the table is removed, and you have to delete its line in `tests/expected.tsv` by hand.

### To say that a failure is expected

There are two ways. Read the message of a failure before you use one.

**A line in `tests/expected.tsv`,** written by hand: the test, the version of GHC or `*`, why, and words that the failure has to have.

- With other words, or if the scripts of the loop crashed, it is red.
- A line without words is refused for a step of the matrix; there each part of the failure's message has to contain the words, or one of them if several are separated by `; `.
- Only such a line, and no mark, excuses that *GHC need not give the value of the machine*.
- It counts also where there is no table yet. When the line is removed, the test is red again, unless the table has a separate mark for it. The table does not repeat the reason.
- A script that has such reasons in its data prints them with its verdicts.

**A mark in the table, by `expect`,** for failures by the thousand: the message of each is used as the reason. A test that passed once has to be named in full; the name of its kind does not mark it, since a loss could otherwise go unnoticed among the others.

**What neither excuses:** a line without words, or a mark, excuses every failure of its test except `different`, whatever the reason. A function of `loop` that is `different`, for which GHC and AnTT have two values, or AnTT one where GHC throws, is red whatever mark it has, and nothing marks it: this kind exists to find these.

### The first run over a GHC

For a GHC without a table the first run writes one.

- **What a step of the matrix refuses** in a first run is red, unless the run was started with `first`.
- **What fails in `loop`, `nofib`, `liquid-property` and `liquid-program`** is expected, since nothing can be lost there yet, except for a function that is `different`, and the run says how many failures it has accepted in this way. `tests/tiers.list` names these kinds, and `taken`, whose refusals are its results. After a run of some of the tests this applies only to the programs for which the table has nothing, until a run of all.
- **Of the other kinds** only those failures are expected whose reason was written down before.

### A proof under a condition

A theorem with a premise that nothing in its tree proves passes, but is shown as *OK, under a condition*. The script of a test reports a condition by a line with `CONDITIONAL: ` and its words.

The table has the first condition that was reported, up to 100 characters; `checked/prove.sh TREE` prints all of them. If that first one is new, for a test that has passed before, or is different from the one in the table, the run names the test and counts it, but this does not make the run red.

| Where it comes from | What it means |
|---|---|
| the word `conditional` in `checked/proofs.list` | the theorem holds only if claims about other functions do |
| `NO CASE` in `checked/cases.list` | no arguments have been found at which the premises of the theorem hold at once |
| `NO SPEC`, which `prove.sh` prints | the plain function is made from the Core: the theorem is proved and holds, but it says only what the Core does, right or wrong |
| *if GHC never finds two pointers equal* | a condition on GHC, as for a function that calls `insert` of `Data.Map`: something that the function reaches has a value on the machine that GHC need not give |
| *if no number below 0 or above 0x10FFFF is made a character* | the same, for a function that calls `chr#`, `unsafeChr` or `unpackCStringUtf8#` directly |
| a handwritten type that is not the one of the function | the theorem may be about fewer arguments |
| `tested NAME` in `checked/proofs.list` | the program has a second version of the function `NAME`, and that it does what the first one did is only tested, by `checked/tested.sh` |
| `only where ..`, for a property | a condition on the arguments |
| for a property about any instance of `Ord` | the instance has to satisfy the laws of the class |

For an example of Liquid Haskell the conditions are in [its section](#the-examples-of-liquid-haskell).

### A test that was removed

A test has no verdict, so the run is red, if it is no longer in its list, or if its run is no longer in `tests/runs.list` or prints nothing about it. If it was removed on purpose, remove its lines in the tables too, and add a line for it in `tests/left-out.tsv`.

This file has the tests that were tried and are not in the suite, each with where it was and the reason. A test is left out only for a good reason, for example that another one covers it, which is then named.

## On GitHub, and on any other machine

**`ci/run.sh TIER` does all of it:**

1. It fetches what the tests need from outside, at the versions that it names: the sources of GHC, nofib, Rattle at the commit in `revisions`, and the Rust that Rattle names. Only for the tier `full` it also fetches what some examples of Liquid Haskell need, by `liquid/make.sh fetch`, and GHC's tests, about 190 MB, by `ghc-tests/make.sh fetch`.
2. It determines the compiler:
   - If both `HC` and `CABAL` are given, they name the GHC, which has to be 9.14.2 or 9.12.5, and cabal.
   - If only one of the two is given, the script stops.
   - Without both it installs cabal and the GHC that `GHC` names, 9.14.2 or 9.12.5, by default 9.14.2.
3. It builds AnTT and its second kernel, `antt-core`. That needs more than 4 GiB of memory for a process, and AnTT's README says 9 GiB; on GitHub's machine, with 4 CPUs and 16 GB, it took 12 to 17 minutes.
4. It runs the test program.

Nearly everything goes into `ci/work`, which can be deleted; the tables go into `tests/`, and four programs of nofib into `checked/programs/`.

### GitHub's runs

- **When:** the tier `ci` runs over both releases at each push, and once a week with nothing from earlier runs except the compiled packages of Hackage. Each tier can also be started manually on its page.
- **The workflow is generated by `haskell-ci`** and must not be edited: see [DEVELOPING.md](DEVELOPING.md#the-workflow-on-github). `haskell-ci` tests the package as it would be published, which has only the test program and not the kit; so its patch calls `ci/run.sh` in the repository instead.
- **What is kept from one run to the next,** also if a test fails:
  - Rattle and AnTT, until a version changes;
  - GHC's sources and what `make.sh` made, of which it makes again what has changed. This includes AnTT's cache of the loop's runs; the kind `proof` uses no cache of AnTT.
- **The test programs** of the properties, of the scenarios, of the loop, of the contracts and of `compare.sh` share GHC's libraries. A program is deleted when it has finished. That of `property` stays for the next run, and is deleted only by `tests/goes.list`, where strace works.
- **The results of a run** are under `results` on its page: the tables, and what the tests printed, as far as the run got.
  - The tables are written at the end of a run. If it was stopped before, they are those of the repository, and those of the other version of GHC always are; the times in them show it.
  - `record` enters the tables here. Do not enter those of a pull request: their version is a commit that GitHub made for that run.

### Limits and times on GitHub

GitHub's documentation gives these limits on 2026-12-24, for a public repository:

- [4 processors, 16 GB of memory and 14 GB of disk](https://docs.github.com/en/actions/reference/runners/github-hosted-runners). A process of AnTT may need 4 GiB.
- [6 hours for a job and 10 GB for the caches of a repository](https://docs.github.com/en/actions/reference/limits). The workflow stops `ci/run.sh` after 305 minutes.
- [A cache is deleted 7 days after its last use](https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching).

**Disk:** after the tests of the tier `ci` the folder that `MADE` names has about 4 GB on the machine on which Prattle is developed, by adding up its parts. The sources and the compilers come on top of that, but not the build of AnTT, whose folder is removed before `make.sh` runs.

**Time:**

| What | Where | How long |
|---|---|---|
| `make.sh`, when it makes all trees | two CPUs of the same machine | about an hour and a half |
| the tests of the tier `ci` after it, on 2026-12-29 | four CPUs of the same machine | 2 hours and 13 minutes; the times of all commands add up to 6 hours and 14 minutes |
| the whole job over GHC 9.14.2, on 2026-12-28, after a push that changed nearly everything, and after a small repair | GitHub | 2 hours and 55 minutes, 1 hour and 57 minutes |
| the same over 9.12.5 | GitHub | 4 hours and 16 minutes, 2 hours and 56 minutes |
