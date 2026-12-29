# Changing Prattle
This page is for people who change Prattle, or move it to another version of GHC. [README.md](README.md) says what Prattle is and explains its terms. [checked/METHOD.md](checked/METHOD.md) says how to prove something about a function. [TESTING.md](TESTING.md) says how the tests are run and how their results are kept.

## Before you start
Follow *Try it* in the README once. Then, in each new shell, set the variables listed there under *To use the scripts by hand*. `ci/run.sh` sets them itself.

| Variable | What it names | Default |
|---|---|---|
| `GHC_TREE` | the sources of GHC joined with its compiler: `checked/release.sh` makes such a tree, or it is a tree built by GHC's build system Hadrian | `../ghc` |
| `RATTLE_TREE` | the Rattle repository | `../rattle` |
| `ANTT` | the program `antt`. Its second kernel, `antt-core`, has to be beside it, or where `ANTT_CORE` says. An `ANTT_CORE` that earlier work has left in the shell takes precedence over the one beside `antt` | `antt-target/release/antt` |
| `MADE` | the folder for everything that is made | `made/` |
| `CPUS` | the numbers of the CPUs to use, with commas between them | `0` |
| `CLONES` | the folder of the two repositories with examples of Liquid Haskell that state no license; `liquid/make.sh fetch` fills it | `clones` in `MADE` |
| `QUICKCHECK_DB` | a package database of cabal with QuickCheck, and for some of these examples with `vector` | the first that has QuickCheck, among those of cabal for this GHC |
| `SLOW` | the factor for every time limit, on a slow machine | `1` |
| `MEMORY` | the memory limit for each process, in KiB; not less than 3145728, which AnTT needs to start | `4194304` |

The commands below use this short name for the test program. Write `cabal` in it if that is the name you have:
```sh
t() { cabal-3.18.2.0 run prattle-tests -- "$@"; }
t smoke                  # a tier: smoke, ci or full
t check.Cuts proof.Tree  # tests by name, or all of one kind, as in t check; but t matrix prints the map of the matrix
t show                   # how the results stand, and what fails though it is not expected to
```
The program first runs `make.sh`, which skips each step whose inputs have not changed. All trees are one step, `trees`, which rebuilds each tree for which something has changed: its program, a module that the program imports, its hand files, or its line in `checked/proofs.list`. A change in what all trees are made from, such as `trusted/`, `checked/library/` or a script that makes trees, rebuilds all of them, which takes long; `checked/madeof.sh` lists all these files. The steps `tools`, `plugin`, `library` and `primitives` also run again if something else has changed what they left in `MADE`. At the end, `make.sh` replaces equal files in the caches of AnTT by links, since they would otherwise take up gigabytes. So do not modify any of these files; AnTT replaces them instead of modifying them. With `MAKE=no` it makes nothing. If something then needs to be made, only the tests of `law` and `matrix` have a verdict, and `make.kit` if only the trees need to be made.

## Which files to edit
In the column *Written by*, `hand` means *not generated*, and not that a person typed the files: Claude, an AI model, wrote most of them.

| Folder | Written by | Rule |
|---|---|---|
| `trusted/` | hand | Every theorem rests on it. Keep it short. After any change `checked/prove.sh` stops until you have read it and run `checked/prove.sh accept kit`; the same holds for some files in `checked/tree/`. |
| `checked/`, `loop/`, `partners/`, `ci/` | hand | AnTT, GHC or a test checks it. Some of their files are written by commands: `checked/originals.record` by `make.sh accept`, `checked/statements.record` and `checked/definitions.record` by `checked/prove.sh accept TREE` and `checked/prove.sh accept kit`, `loop/standing.json` by `python3 loop/standing.py accept`, `partners/record` by `partners/partners.sh accept`, and `checked/library/lookup_bitmap.antt`, which contains GHC's table of character categories, by `python3 checked/categories.py $MADE`. |
| `tests/` | hand | The test program writes the tables in a folder that is named by a version of GHC, such as `tests/9.14.2/`. The first full run creates them. |
| `.github/workflows/` | `haskell-ci` | Never edit it, see below. |
| `liquid/` | hand | The converter of the examples of Liquid Haskell. In `originals/`, with `originals.tsv`, are texts by other authors: `originals.py take` copies them from the repositories, and `list.py` writes `list.tsv` from these. |
| `ghc-tests/` | hand | What runs the tests of GHC's testsuite. `list.tsv` is written by `list.py`; the tests are fetched into the folder of `MADE`. |
| the folder of `MADE`, and `Board.hs`, `Move.hs`, `Puzzle.hs`, `Gcd.hs` in `checked/programs/` | `make.sh` and the tests | Never edit them. Git ignores them. The four programs are copied from nofib by `checked/nofib.sh`. |

## What each test is for
| Test | The question |
|---|---|
| `make.kit`, `make.trees` | Does everything compile, print and link? Does each hand file still fit into the printed file, and does AnTT accept the result? |
| `proof.MODULE` | Has `make.sh` finished each tree of this module, from the current files? Is the Core of the tree the one that GHC now prints and the linker now links? Is there a theorem for each name of its line in `checked/proofs.list`, stated again by `checked/said.py`, and a case in which its premises hold? If the line has a module of `checked/properties/`, the names are those properties in it that have no line `-- not proved: ` or `-- refuted` above them, and each needs a second theorem, `p_NAME-cannot-fail`, which `checked/properties/stated.py` states again. Do AnTT and its second kernel accept all of it, without AnTT's cache from earlier runs and with no part left open, and does no file of it assume anything? Do the theorems hold where `checked/definitions.record` says, and do their names still stand for the same things? Has the current version of the files of the kit that they rest on been read? |
| `check.Spelled`, `Alike`, `Lists`, `Repairs`, `Wild`, `Literals`, `Addresses`, `Categories`, `Reached`, `Calls`, `Coerce`, `Optimised`, `Tools`, `Fields`, `Weaker` | Does the machine give what GHC gives at `-O0`, on the expressions in `checked/tests/`? `Weaker` has those where it gives less on purpose |
| `check.Prims`, `check.bounds` | The same for the operations that are built into GHC and have a row here, at edge values. Those on addresses are in `check.Addresses`. The row `printer`, `seq`, `coerce` and `reallyUnsafePtrEquality#` are in neither |
| `check.Cuts` | The same for the cuts, at edge values, and mostly at arguments that throw or do not terminate. Left out are the functions that make exceptions, whose cuts say less than GHC on purpose; an argument that throws, for most shifts and for `rotate`; and `rotate` at a distance below 0 |
| `check.tested`, `check.testedWaterBill` | Does the second version of a function that such a line of `checked/checks.list` names return the same as the first? |
| `check.long`, `check.longText` | Is a program with a text of 30,000 characters printed in less than 90 seconds, and does `start.sh` accept a function with one of 1,500? |
| `check.linktest`, `check.Linking`, `check.Packages` | Does the linker find the right definition, and stop where it should? |
| `check.versions` | Does GHC use the `containers` that is printed when another one is available, and does the linker stop when that one is forced on it? |
| `check.askedFor` | Is a NAME of `checked/proofs.list` the function that the linker takes it for, where another module has a function with this name? |
| `check.sameNames` | Is a type of the program distinguished from one of GHC's library, or of a package that is not printed, where both modules have the same name? |
| `check.dots` | Does the linker refuse an operator `.` of the program beside a function `dot`, since both would have the same name in AnTT? |
| `check.shut` | Does a type keep its constructors where a `.hs-boot` file declares it without them? |
| `check.rules` | Does the plugin stop at a module with `RULES` pragmas, but not at a `SPECIALISE` pragma? |
| `check.oneFile` | Does `put.sh` stop where two functions, or a function and a handwritten module, would have the same file `EqNAME.antt`? |
| `check.zlib`, `fill`, `lazy`, `chess` | Do larger programs give the same on the machine and in GHC? |
| most other checks, such as `check.insert` | Does a plain function give what GHC gives, on the inputs in `checked/inputs/`? `check.names` tests whether that comparison detects a different constructor, `check.literals` whether it refuses an input that it cannot read |
| `check.numbered` | Do the types of a program get the same numbers in each run, whatever order Python has for a set? |
| `check.survey` | Does the survey of nofib find what stops a function only in a method, in a module with the same name as one of the library, or in an instance? |
| `check.agree` | Does the comparison of the loop report for pairs of functions where they differ, and where one has a value and GHC does not terminate? |
| `check.marks` | Is a theorem marked if its function gets a character from a function of GHC that does not check the number, and does GHC still have each of these functions? |
| `check.neighbours` | Do the tests of the cuts and of the rows reject about 600 likely mistakes in them, each written as a Haskell function? `tests/neighbours/known.list` has those that pass, and why. The machine is not run |
| `check.language`, `check.languageSome` | Does each definition of the printed library have the type that it has in GHC's build, and have all options for GHC in the cabal files of these libraries been read? The second one covers twelve modules, for the tier `ci` |
| `check.second`, `check.secondLibrary` | Does a second printer of Core, whose author had not seen the first one, print the same, for the programs and tests, and for the library? [Its page](checked/second/DECISIONS.md) says what that author decided independently, and which conventions, C8 to C17, were added later by an author who had read both |
| `check.decoder` | Does `checked/programs/Zlib.hs` give what zlib gives, on some thousand streams that are generated here, both valid and invalid? |
| `check.old-decoder`, `old-endless`, `old-lazy`, `old-need`, `old-say` | Does AnTT still accept the proofs over earlier designs in [`checked/old/`](checked/old/README.md), whose theorems no current proof has? |
| `check.specFirst` | Were the wish and the properties of an example in git's history before its program, for each example of `checked/order.list` that claims it? `checked/order.sh NAME` shows the commits. Some were made in the repository in which we work, and the public one has no such history for these: the test then reports this as a condition |
| `check.byHand` | Does GHC give the values that were written by hand beside the cases in some modules of `checked/tests/`? This is needed because the machine agrees with GHC even where GHC is wrong |
| `check.play` | Does `checked/play/play.sh`, which opens a program for people who know no Haskell, respond as it should, also to nonsensical input? |
| `check.stated`, `check.statedOrd` | Do the theorems use an instance that was written by hand, and not one made from its Core? |
| `check.partners` | Do the contracts in Rattle's library still have the words that `partners/rows.table` quotes, and agree with GHC's functions as before? It does not detect other changes in a contract, such as a new `requires`. `partners/undo` is an example beyond that, which no test runs: a function proved equal to what such a contract says |
| `loop`, `check.loop`, `check.loopFill`, `check.loopPay` | Does the plugin translate Core with the meaning that it has in GHC? See *To AnTT and back* |
| `nofib` | Which functions of nofib does Prattle refuse, and why? `nofib.PROGRAM.printed`: does GHC still accept the program? |
| `take`, `run`, `ok`, `property`, `wrong`, `allowed`, `changed`, each with `.MODULE` | The steps of the matrix, for each module except where `tests/steps.list` says why not: TESTING.md says what each step checks, under *What each step checks* |
| `check.reached` | Does each cut and each operation that is built into GHC occur in a program that `run` has linked for some module? |
| `matrix` | Is each Haskell file a row of the matrix, or is there a reason why not, does each hole there have its reason, and do two steps contradict each other? See *The matrix* in TESTING.md |
| `fault.matrix`, `fault.pool` | Is a fault in a hand file or in a property detected by one step of the matrix, and by no other? Do `take`, `run`, `ok` and `proof` report it where something is missing or wrong in what they rest on, such as in what GHC gave? |
| `fault.linker`, `fault.printer`, `fault.trees`, `fault.updates`, `fault.machine`, `fault.tests`, `fault.steps` | If there is a mistake, does a test fail? Each plants faults in a copy: in the linker; in the plugin, the cuts and the operations; in a finished tree, or in a file that it is made from; in GHC's files; in the machine written in Haskell, after comparing it with the one in AnTT; in a small kit for the test program, and in another one for `make.sh` and `prove.sh` |
| `fault.once` | Does the test program run a command again where something that it used has changed, and skip it where nothing has? This runs in a small kit under `MADE`, with a change of each kind |
| `fault.scenarios` | Do the kinds of the ten everyday programs detect a wrong example of the wish, a wrong version that is rejected by a property other than the one it is meant for, and a property that is always true? |
| `fault.specFirst`, `fault.decoder` | Does `check.specFirst` detect a history in the wrong order, in small repositories made for that, and `check.decoder` each of 49 mistakes planted in the decoder? |
| `taken` | Which of the programs in `tests/taken.list`, which Prattle refused when they were entered, does it accept now, and does each refusal have the same message as before? |
| `fault.loop` | Is the text still there that each fault in `loop/faults.py` replaces? It uses the files that `check.loopFill` and `check.loopPay` leave, for what is printed as Haskell, and those that `python3 loop/faults.py none` leaves, for the faults on texts, so run these first. The faults are planted by `python3 loop/faults.py`, which is not a test; `python3 loop/faults.py seen` then says for each what detected it |
| `proof.props/NAMEProps` | Does AnTT accept the proof of a property in `checked/properties/`? A property without a proof has a line with the reason above it. Whatever has no theorem and no property is a hole of the matrix, with the reason in `tests/holes.tsv` |
| `check.bite`, `fault.properties`, `fault.verdicts` | Would the tests of the properties detect a false one, is nothing reported as proved that is not, and does nothing pass that was not tried, for example where a run crashes? |
| `check.accept` | Does `make.sh accept` write a hash only if a cut or a row has the name, and does it say which? |
| `check.inputs` | Does `make.sh inputs trees` name everything that a tree is made from? It makes two trees in a kit that has nothing else |
| `check.bars` | Does `make.sh` stop at a line of `trusted/primitives.rows` that is not a row? |
| `check.hands`, `check.leftOpen` | Does the tool that inserts a hand file into the printed file put it into the right place? Does the printed file have a hole for a function that is passed on and may have no value, and not a text that AnTT refuses? |
| `check.onCall` | Does AnTT accept the clause of a function that calls one with a condition on the result of a call, as in `init (init xs)`? |
| `check.written`, `check.provers`, `check.chosen` | Does the tool that writes hand files still write those of some functions on which it once failed, and, in `provers`, of those at which three people stopped who had only the documents, and does each plain function give what GHC gives? Which functions get a file, and with which words? |
| `check.loopFiles`, `check.loopAlso`, `check.loopUnfinished` | Does the loop without proofs keep `f'` and `f` apart, and refuse two functions that would have the same file? Does it report in which clause a value is lacking, also for a local loop? Does it try the texts of a program in `checked/programs/`, and first the numbers that `--also` names? |
| `liquid-property`, `liquid-program`, `liquid-planted`, `liquid-statement` | Does the converter still turn an example of Liquid Haskell into a property that says what the signature says? See *The examples of Liquid Haskell* in TESTING.md |
| `ghc-tests`, `fault.console` | Do programs of GHC's testsuite write on the machine what they write in GHC? Is a fault detected in the model of `IO` that only this kind uses? |
| `law` | Do the pure parts of the test program have the properties in `tests/Laws.hs`? Does the linker give, on 10,000 small randomly generated sets of modules, what a second implementation of its rule gives, and stop where that one stops? These properties are in `tests/LinkerLaws.hs`, the rule in `tests/LinkerRule.hs` |

**What to run after a change:**

| Change | Run |
|---|---|
| `trusted/Link.hs`, `LinkFiles.hs`, `link.sh` | `t law check.linktest check.Linking fault.linker proof.tools/Link`. If the rule has changed too, change `tests/LinkerRule.hs`. Two functions of the linker, `splitOn` and `meaningIn`, have theorems |
| `trusted/PrintCore.hs`, `PrintNames.hs`, `print.sh` | `t check proof loop nofib taken fault.printer fault.updates`, and then `python3 loop/reach.py`: its table, `$MADE/loop/reach/table.md`, lists the cases of the plugin, the rows and the cuts whose loss is detected neither by a test in `checked/tests/` nor by a function of the kind `loop`. It uses some modules of these tests, and at most three functions for each case, so it may list one that another test detects. If you have an hour, run `t ghc-tests` too |
| `trusted/primitives.rows`, `trusted/Primitives.hs`, `trusted/cuts.core`, `trusted/moved.modules` | the same, and see the sections below; for a new cut or row write a likely mistake in it into `tests/neighbours/Mine.hs`, or else `check.neighbours` is red |
| `trusted/Core.antt`, `Machine.antt` or `Int64.antt` | `t check proof loop fault.machine`. Make the same change in the Haskell file of this name in `checked/machine/`, and in the second version of the machine, `checked/tree/Run.antt`, with its proof in `Sound.antt` |
| `checked/tree/` | `t proof property fault.trees` |
| a hand file | `./make.sh trees`, then `t proof.MODULE ok.MODULE`. If it prints `CHANGED:` or `NEW:`, read what that names, and run `checked/prove.sh accept TREE` |
| `checked/library/`, or a script in `checked/` | `t check proof loop nofib fault.trees fault.steps`. The README has the figures of `nofib` |
| a program in `checked/programs/` that has properties | for `Tree.hs`: `t property.Tree wrong.Tree allowed.Tree changed.Tree`, and `t proof.props/TreeProps`, if `checked/proofs.list` has such a line. For `Gcd`, `Move` and `Puzzle` the module of properties has a different name, which `checked/properties/of.sh` lists |
| `checked/programs/Zlib.hs` | `t check.decoder fault.decoder check.zlib proof.Zlib` |
| `checked/properties.sh`, a script in `checked/properties/`, or its folder `harness/` | `t check.bite property wrong allowed changed fault.properties fault.verdicts fault.trees proof.props/OrderProps`; for `harness/`, `Say.hs` or `Said.hs` also `t liquid-planted liquid-statement`, whose tests are generated by the same modules with other words in `CHECKING` |
| `checked/once.py` | `t fault.steps fault.trees` |
| `liquid/` | `t liquid-planted liquid-statement`, and the kind `liquid` for a new rule |
| `ghc-tests/` | `t fault.console ghc-tests.console/ matrix` |
| a script in `loop/` | `t loop check.loopFill check.loopPay check.chosen fault.steps`, and `python3 loop/faults.py` |
| `checked/run.py`, `checked/theorems.py`, `loop/survey.py` | `t fault.pool fault.matrix take run ok check.reached` |
| `tests/` | `t law matrix fault.tests fault.once fault.steps fault.verdicts fault.pool fault.matrix` |
| `make.sh`, `checked/prove.sh`, `checked/on` | `rm $MADE/stamps/* $MADE/trees/*/finished`, or else no step runs again, then `t fault.steps make proof fault.trees loop` |
| anything, before you publish it | `t ci` |

A program that you start yourself, such as one with a planted fault, can use memory without limit. `checked/on COMMAND...` runs it on `CPUS` and with the limit of `MEMORY`.

## A new program with a proof
1. Put it into `checked/programs/Mine.hs`. The functions that you want theorems for have to be exported.
2. Run `checked/start.sh $MADE/trees/mine checked/programs/Mine.hs NAME...`. It lists the functions that need a hand file, each one before the functions that call it. It exits without an error even if it prints `REFUSED`.
3. Write the hand files `checked/proofs/mine/NAME.antt`, as METHOD.md says. The first line is `-- by hand: NAME`. `checked/put.sh $MADE/trees/mine checked/proofs/mine` puts them into the printed files, and stops if there is no place for a part or if AnTT rejects the result.
4. Add the line `mine Mine NAME...` to `checked/proofs.list`. From now on `make.sh` makes the tree, and `t proof.Mine` tests it. If the test reports that a theorem has no case, write arguments for one into `checked/cases.list`, as METHOD.md describes. It is red with `NEW:` until you have read what it reports about each theorem and have run `checked/prove.sh accept mine`. This command records in `checked/definitions.record` for which arguments the theorems hold, and what the names in them stand for.
5. To compare a plain function with GHC, write the arguments of some calls into `checked/inputs/Mine.NAME`, which the step `run` reads too. Write one call per line, in Haskell, with plain literals and constructors: `[1 .. 5]` or `0x10` is refused. Then add the line `NAME | ^NAME: 12 inputs, 0 different, 0 outside | checked/compare.sh $MADE/trees/mine checked/programs/Mine.hs NAME checked/inputs/Mine.NAME` to `checked/checks.list`, with the number of your inputs. The first word is the name of the test, and *outside* is the number of inputs that the condition of the hand file excludes.
6. Write its properties, `checked/properties/MineProps.hs`, and wrong versions, `checked/properties/wrong/Mine.txt`, as METHOD.md describes under *Properties*: they are written before the program, by somebody who has not seen it. Whatever has not been written is a hole. `t matrix.holes` is red until `tests/holes.tsv` has the reason, and the new number and mark, which the test prints. `t matrix.codes` is red until `tests/codes.list` counts the new files. In this list the class `hardening` takes each file that no other line names: name both files under `customer` if the author of the properties had not seen the program, and name the program under `program` if there are no properties. If you run `checked/properties.sh` directly, it requires the reason in `checked/properties/without.list` for a program without properties, and in `checked/properties/wrong/without.list` for one without wrong versions.

## An operation that is built into GHC
When the linker stops at `a primitive operation without a meaning`, the operation has no row in `trusted/primitives.rows`. A row has a scheme, the names of operations, and a hash of the text that GHC's table `primops.txt.pp` has for them. If the message ends with `known to the printer, but not as it is used here`, there is a row, and what is missing is a form in `trusted/PrintCore.hs`. If the linker prints `not in primops.txt.pp by this name`, the operation works on vectors, or reads or writes memory by the type of an element; GHC's build adds such operations to that table. Of these, `entries` in `Primitives.hs` adds `indexCharOffAddr#`, `indexWord8OffAddr#` and `indexWordOffAddr#`. For `indexInt16OffAddr#` and others of this form, add the element, `Int16`, to the list there. For any other one, `entries` needs an entry with its type. No test notices when GHC changes such an operation.
1. If a scheme fits, add the name to its row. If none does, write a new scheme, as a case of the function `meaning` in `trusted/Primitives.hs`, and a row with an empty hash. A scheme makes the definition from the type of the operation.
2. Run `./make.sh tools primitives check`. It stops at the row, since its text has not been read yet. Read the entry in the table, and what GHC's code generator does, in `compiler/GHC/StgToCmm/Prim.hs`.
3. Run `./make.sh accept 'SCHEME'`, with the scheme exactly as in the row. This writes the hash.
4. Run `t check.Prims`. The expressions for the new operation are generated from its type. The expected numbers of tests and of elements are in the line `Prims` of `checked/checks.list`, and for a shift the number of shifts is in the line `bounds`; change them there. For an operation on addresses no expressions can be generated: add its scheme to those that `primTest` in `checked/PrimTest.hs` leaves out, write expressions into `checked/tests/Addresses.hs`, and run `t check.Addresses`.

An operation on a type that the machine does not have, such as `Double#`, needs more: a new kind of value in the machine, a form in the plugin, a type in `checked/tree/Types.antt` and `Related.antt`, and the proof in `Sound.antt`.

**A cut** is added in the same way: a line in `trusted/cuts.core`, `./make.sh check`, `./make.sh accept 'NAME'` with the name as it is in the message, some expressions in `checked/tests/Cuts.hs`, and the numbers in the line `Cuts` of `checked/checks.list`.

## A hand file for a loop of GHC's library
1. Take a program that uses the loop, or write a small one, and make its tree. The list of `start.sh` has the name of the loop, for example ``List`reverse``: the module without `GHC.Internal.`, a backquote, and the name.
2. Write the hand file beside those of the program. Its first line is ``-- by hand: List`reverse``. Write `_` for each type in it, so that it fits every use, and try it on a program that uses the loop at two types.
3. When `put.sh` accepts it, move it to `checked/library/`. From then on it serves every program that reaches the loop. A loop with a class constraint has to be in `checked/library/` from the start.
4. Keep a program in `checked/proofs.list` that reaches the loop. Otherwise `./make.sh trees` stops and names the file, since nothing would prove it.

## After an update of GHC
**A new release.** Change the version in `ci/run.sh`, with the commit of the sources; in `cabal.project`; in `tested-with` of `prattle.cabal`, from which the workflow is generated, and in `.github/haskell-ci.patch`, whose context names the version; in the README and in THIRD-PARTY.md, both with the commit; and in the lines of `tests/expected.tsv` that hold for the new version too. Then run `GHC=VERSION CI_DIR=/some/new/folder ci/run.sh smoke`. For the commands below, set the variables again as in the README, but with this folder for `w`. Otherwise they use the old GHC. The kind `ghc-tests` runs nothing for a release other than the one of its list: change the commit in `ghc-tests/make.sh`, and the release in the first line of `ghc-tests/list.tsv` and at the end of `ghc-tests/list.py`; run `ghc-tests/make.sh fetch`, and generate the list again with `ghc-tests/list.py`, whose first lines explain how.

**A tree that Hadrian has built** can be used as `GHC_TREE` as it is. It needs its submodule `nofib`, which GHC's build does not need: `git submodule update --init nofib` in that tree fetches it, and `git -C nofib checkout COMMIT`, with the commit that `ci/run.sh` names, selects the version that the survey reads. An older GHC, such as 9.14.2, refers to a nofib without the folder `nofib-common`. For a tree built by Hadrian, `make.sh` writes the commits of GHC and Rattle into the file `revisions`; for a release it writes them only into `MADE`.

`make.sh` stops where a handwritten definition may no longer fit, and prints which one:

| It stops at | What to do |
|---|---|
| `STOP: NAME: the original has changed`, with the text before and now | Read both. If the meaning has changed, change the cut or the row. Then run `./make.sh accept 'NAME'`, with the quotes, since a name may contain a blank or a `$`; for a row, NAME is its scheme. |
| `STOP: NAME: GHC has no longer NAME` | Look for the new name. If a module moved, see *Names that moved* below. |
| `two modules of GHC's library would be printed under one name` | The same. |
| a scheme that `does not fit the type`, a row with `not one entry in primops.txt.pp`, or a line that is `neither a row nor a remark` | Change the row. |
| `print.sh gives these constructors other fields` | Change the flags in `trusted/print.sh`. |
| `these modules should be printed` | GHC did not compile a module of its library here, or the plugin printed it under another name: `MADE/library.out` says which. For another name see *Names that moved* below. If the module can never be printed, name it in `library` in `make.sh`. |
| the plugin does not compile | A name in GHC that it uses has been removed or has moved. |
| the linker, at a name | Nothing defines the name here: it needs a row, a cut, or its module printed. The message says what calls it. |
| `the printed file has no place for: NAME`, or `AnTT refuses` | GHC's library defines a function differently, so its clause is different. Change the hand file until it fits. But do not edit `checked/library/lookup_bitmap.antt`: `python3 checked/categories.py $MADE` prints it again. |
| `the statements depend on texts of the kit that differ from the accepted ones` | A file of `trusted/`, or one of `checked/tree/` that gives a statement its meaning, differs from what `checked/definitions.record` has. Read what has changed in it, check that each statement still says what it should, and run `checked/prove.sh accept kit`. |
| `CHANGED:`, `NEW:` or `GONE:`, in `checked/prove.sh` | One of these differs from what `checked/definitions.record` has: a condition, a plain function, an instance, a reason to count the tree separately, or `Own`, what the tree says about the data types of the program. Read it, for `Own` the file `antt/src/Own.antt` of the tree, and run `checked/prove.sh accept TREE`. The record is the same for all versions of GHC: where two of them differ, the test is red with one of them. |
| `AnTT gave no answer` | A limit of memory or time was reached. Raise `MEMORY` or `SLOW`. |
| `from .. is not the version that the kit is for` | A program of nofib has changed. Use the nofib that `ci/run.sh` names. Or read what has changed, correct the line numbers in `checked/nofib.sh` and the places `@LINE:WORD` in `checked/properties/wrong/` (`Bezout.txt`, `Rook.txt`, `Trips.txt`), and then change the hash. |

`./make.sh accept 'NAME'` replaces all old hashes by the new one, including a hash for another version of GHC. `./make.sh also 'NAME'` adds the new hash to them, for a version that Prattle supports too. Both print each name with its hash, and stop before they write anything if no name is given, or one that no cut and no row has. A hash shows only that GHC's text has been read, not that the handwritten definition is right.

A line `notice:` does not stop `make.sh`. At each run of its step `check`, `make.sh` repeats what the notices are about, and the test program shows this as a condition of `make.kit`; `MADE/check.out` has the full output. A notice means that a text is the same, but something that it depends on is not. Read that, and run `t check.Prims check.Cuts check.Addresses`. Nothing else shows that an operation behaves differently while its entry in GHC's table is unchanged.

**Names that moved.** Up to 9.12, GHC keeps the lowest modules of its library in two separate packages, and `GHC.Internal.Types` is `GHC.Types` there. The plugin prints the later names for every version, by the rule in `trusted/PrintNames.hs`, so the linker, the cuts, the hand files and the scripts use only these. `print.sh` and `make.sh` have the same rule, to find the sources. If a later GHC moves a module whose names the scripts contain, as `checked/codes.py` contains those of the types, change this rule. `trusted/moved.modules` is only for the linker and for the check of the originals: a line there treats the names of one module as those of another, and has no effect on the scripts. It lists the one module that became a part of another.

Finally run `t ci`. For a version without a table every failure is new, but failures in the first run of `loop`, `nofib`, `liquid-property` and `liquid-program` are marked as expected immediately, except a function that is `different`. Read the failures, and mark those that are right with `t expect VERSION NAME...`.

**After an update of Rattle** change its commit in `revisions`, which `ci/run.sh` reads, in the links of the README, and in THIRD-PARTY.md. If Rattle requires a different Rust, change `rust_hash` in `ci/run.sh`. Then run `ci/run.sh fetch`, which downloads this commit and builds its AnTT, and `t ci`. Until then the tests use the old Rattle and the old AnTT, without a warning. Compare the files that [THIRD-PARTY.md](THIRD-PARTY.md) lists with the new ones.

## To AnTT and back
A fault in the plugin is in every statement, so no proof can show it. The tests `loop` compare with GHC instead. They take a Haskell function, have AnTT compute its clause, print the clause as Haskell, and have GHC run both on up to 3,000 generated arguments. A function is called *different* if for some argument the two have different values, or if the clause has a value where GHC throws. It is called *weaker* if the clause throws, or does not finish in time, where GHC has a value. Otherwise it is called *closed*. This is a comparison, not a proof.

- **How much was compared** is printed next to the word *closed* in the output of `loop/noproof.py`, and is in `loop/standing.json` for the functions that have run since this has been counted: for how many arguments both sides had a value, and how many different values there were, counted up to 20. If a function returned the same value for every argument that was tried, this says little about it. If neither side had a value for any argument, the function is refused.
- **What is not compared.** An argument for which GHC does not finish within a tenth of a second is counted; after 50 of these GHC gets only a twentieth of that time, and after 500 no more arguments are tried. The printed function has one second where GHC has a value, and a tenth of a second after the first time that this was not enough; after 50 such arguments no more are tried. If the printed function has a value where GHC did not finish, this is counted separately and is not a difference: GHC may only be slow, or the clause may be wrong. If one part of a result throws, as in `(length s, head s)` for the empty string, the function in AnTT has no value at all; such arguments are counted too. The following are never tried: an argument that throws itself, a number beyond 64 bits that does not occur in the program, and a list with twelve elements or more, except strings.
- **Characters and strings.** For AnTT a `Char` is its number, so the printed function works on numbers. Its arguments and results are converted where it is compared with the original, also inside lists, pairs and data types. The results are compared as numbers: if the printed function returns a number that is not a character, this counts as a difference.
- **The strings that are tried** are the empty string, single characters at the edges, such as a line feed or the last character, those in `NAME.texts`, if there is such a file beside `NAME.hs` or in `loop/programs/everyday/`, with one Haskell literal on each line, and the literals in the program; then parts of these, and these with one character changed. Many functions look for a certain format, such as `09:30`, which no random string has. So a program whose functions read text should have such a file, with strings that the program really gets.

`python3 loop/standing.py` does the same without the test program, and `python3 loop/standing.py Small` only for the files with this word in their name. `python3 loop/clauses.py 60 660` draws 60 functions of nofib that Prattle does not refuse, with the seed 660, and reports for how many of them AnTT computes the clauses; `t take.nofib/` has to run before it, since the script draws from the files that this step leaves in `MADE`.

## The workflow on GitHub
[haskell-ci](https://github.com/haskell-CI/haskell-ci) generates `.github/workflows/haskell-ci.yml` from `prattle.cabal`, `cabal.project`, `cabal.haskell-ci` and `.github/haskell-ci.patch`. Do not edit it: the next `haskell-ci regenerate` would silently remove the change.
- **The versions of GHC** are those of `tested-with` in `prattle.cabal`. 9.12.5 is included beside 9.14.2 so that Prattle does not come to depend on one version. haskell-ci does not support 9.12.5 yet and silently leaves it out, so the patch adds its job. A haskell-ci that supports it will stop at the patch; then the job has to be removed from the patch. The results for a version are in `tests/`, in a folder with its number; a version without a folder has no recorded results.
- **The rest** is partly in fields of `cabal.haskell-ci`, such as the Ubuntu packages and the time limit, and partly in the patch: the job for 9.12.5, when the workflow runs, the caches, the call of `ci/run.sh`, and the results to download. To change the patch, remove the line `github-patches` from a copy of `cabal.haskell-ci`, and generate the plain workflow with that copy. Edit a copy of the result, and generate the patch from the two with `diff -U5`, with the paths `a/.github/workflows/haskell-ci.yml` and `b/.github/workflows/haskell-ci.yml`. With only three lines of context, the patch would still apply once haskell-ci supports 9.12.5, and there would be two jobs for it.

Then run `haskell-ci regenerate` twice. Both runs have to give the same file.

## What no test notices
After a change these places have to be read:
- **The language of a library module, where it changes no type,** in `trusted/print.sh`. The script takes it from the cabal file of the library. `check.language` compares only the type of each definition with the one in GHC's build.
- **The cuts that say less than GHC on purpose:** those that build an exception.
- **A cut** that is wrong at values that `checked/tests/Cuts.hs` does not have.
- **Whether what a name in a statement stands for is right,** such as the plain function or its condition. The tests only notice that it has changed, by `checked/definitions.record`: read the change, and run `checked/prove.sh accept TREE`. For the files of the kit on which the statements rest, all of `trusted/` and some of `checked/tree/`, the record has a hash of the entire file. So `prove.sh` stops at any change there, even in a comment, and names the file, but not what has changed in it: `git diff` shows that. For AnTT's libraries, Rattle's integers and `Own.antt`, too, the record shows only that something in one of them has changed. In `Own.antt`, check whether each constructor has the number that it has in Haskell: with two of them exchanged, a theorem about another function would pass, and `prove.sh` can only compare with the output of the script that wrote the file.
- **A script written to deceive.** `checked/faults.sh trees` covers what we tried: a script that makes proofs writes into the file of another script, or gives the answer of a script that checks. We did not try a script that replaces `prove.sh`, AnTT or GHC, that keeps running after it should have finished, or that also changes what `prove.sh` compares with, such as a hash in `MADE/stamps` or a file of `checked/tree/`.
- **Any other theorem in a hand file,** if it is removed or gets an additional premise, unless it was given a line in `checked/definitions.record`, `TREE theorem MODULE.NAME 0`, before `checked/prove.sh accept TREE`, like `wrong-input` of `sums`.
- **The order in which the arguments of an operation on `Int#` are evaluated.** For some programs it differs from the order in GHC. GHC has no fixed order either, the value is the same where there is one, and no theorem says that something throws.
