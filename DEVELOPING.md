# Changing Prattle
This page is for people who change Prattle, or move it to another version of GHC. [README.md](README.md) says what Prattle is and explains its terms. [checked/METHOD.md](checked/METHOD.md) says how to prove something about a function. [TESTING.md](TESTING.md) says how the tests are run and how their results are kept.

## Before you start
Follow *Try it* in the README once. Then, in each new shell, set the variables listed there under *To use the scripts by hand*. `ci/run.sh` sets them itself.

| Variable | What it names | Default |
|---|---|---|
| `GHC_TREE` | the sources of GHC joined with its compiler: `checked/release.sh` makes such a tree, or it is a tree built by GHC's build system Hadrian | `../ghc` |
| `RATTLE_TREE` | the Rattle repository | `../rattle` |
| `ANTT` | the program `antt`. Its second kernel, `antt-core`, has to be in the same folder, or where `ANTT_CORE` points | `antt-target/release/antt` |
| `MADE` | the folder for everything that is made | `made/` |
| `CPUS` | the numbers of the CPUs to use, with commas between them | `0` |
| `SLOW` | the factor for every time limit, on a slow machine | `1` |
| `MEMORY` | the memory limit for each process, in KiB; not less than 3145728, which AnTT needs to start | `4194304` |

The commands below use this short name for the test program. Write `cabal` in it if that is the name you have:
```sh
t() { cabal-3.18.2.0 run prattle-tests -- "$@"; }
t smoke                  # a tier: smoke, ci or full
t check.Cuts proof.tree  # tests by name, or all of one kind, as in t check
t show                   # how the results stand, and what fails though it is not expected to
```
The program first runs `make.sh`, which skips each step whose inputs have not changed. All trees are one step, `trees`: a change in one hand file, or in one module of properties, rebuilds all of them, which takes over an hour on two CPUs. With `MAKE=no` it makes nothing. If something then needs to be made, only the tests of `law` have a verdict, and `make.kit` if only the trees need to be made.

## Which files to edit
In the column *Written by*, `hand` means *not generated*, and not that a person typed the files: Claude, an AI model, wrote most of them.

| Folder | Written by | Rule |
|---|---|---|
| `trusted/` | hand | Every theorem rests on it. Keep it short. |
| `checked/`, `loop/`, `partners/`, `ci/` | hand | AnTT, GHC or a test checks it. Four of their files are written by commands: `checked/originals.record` by `make.sh accept`, `checked/statements.record` by `checked/prove.sh accept TREE`, `loop/standing.json` by `python3 loop/standing.py accept`, `partners/record` by `partners/partners.sh accept`. |
| `tests/` | hand | The test program writes the tables in a folder that is named by a version of GHC, such as `tests/9.14.2/`. The first full run creates them. |
| `.github/workflows/` | `haskell-ci` | Never edit it, see below. |
| the folder of `MADE`, and `Board.hs`, `Move.hs`, `Puzzle.hs`, `Gcd.hs` in `checked/programs/` | `make.sh` and the tests | Never edit them. Git ignores them. The four programs are copied from nofib by `checked/nofib.sh`. |

## What each test is for
| Test | The question |
|---|---|
| `make.kit`, `make.trees` | Does everything compile, print and link? Does each hand file still fit into the printed file, and does AnTT accept the result? |
| `proof.TREE` | Has `make.sh` finished the tree, from the current files? Is there a theorem for each name of its line in `checked/proofs.list`, stated again by `checked/said.py`, and a case in which its premises hold? If the line has a module of `checked/properties/`, the names are those properties in it that have no line `-- not proved: ` or `-- refuted` above them, and each needs a second theorem, `p_NAME-cannot-fail`, which `checked/properties/stated.py` reads. Do AnTT and its second kernel accept all of it, without AnTT's cache from earlier runs and with no part left open, and does no file of it assume anything? |
| `check.Spelled`, `Alike`, `Lists`, `Repairs`, `Wild`, `Literals`, `Reached`, `Optimised`, `Tools`, `Fields`, `Weaker` | Does the machine return the same as GHC at `-O0`, on the expressions in `checked/tests/`? `Weaker` has one where the machine deliberately returns less |
| `check.Prims`, `check.bounds` | The same for each operation that is built into GHC and has a row here, at edge values |
| `check.Cuts` | The same for each cut, at edge values, at arguments that throw, and at arguments that do not terminate |
| `check.linktest`, `check.Linking`, `check.Packages` | Does the linker find the right definition, and stop where it should? |
| `check.zlib`, `fill`, `lazy`, `chess` | Do larger programs give the same on the machine and in GHC? |
| most other checks, such as `check.insert` | Does a plain function return the same as GHC, on the inputs in `checked/inputs/`? `check.names` checks whether that comparison notices a different constructor |
| `check.stated`, `check.statedOrd` | Do the theorems use an instance that was written by hand, and not one made from its Core? |
| `check.partners` | Do the contracts in Rattle's library still say the same, and agree with GHC's functions as before? `partners/undo` is an additional example, which no test runs: a function proved equal to what such a contract says |
| `loop`, `check.loop`, `check.loopFill`, `check.loopPay` | Does the plugin translate Core with the meaning that it has in GHC? See *To AnTT and back* |
| `nofib` | Which functions of nofib does Prattle refuse, and why? `nofib.PROGRAM.printed`: does GHC still accept the program? |
| `fault.linker`, `fault.printer`, `fault.trees`, `fault.updates`, `fault.machine`, `fault.tests`, `fault.steps` | If there is a mistake, does a test fail? Each plants faults in a copy: in the linker; in the plugin, the cuts and the operations; in a finished tree, or in a file that it is made from; in GHC's files; in the machine written in Haskell, after comparing it with the one in AnTT; in a small kit for the test program, and in another one for `make.sh` and `prove.sh` |
| `fault.loop` | Is the text still there that each fault in `loop/faults.py` replaces? For the code printed as Haskell it reads the files that `check.loopFill` and `check.loopPay` have left, so run these first. The faults themselves are planted by `python3 loop/faults.py`, which is not a test |
| `property.MODULE` | Does QuickCheck find no counterexample to a property in `checked/properties/`? `property-theorem.MODULE`: does AnTT accept the proof of it? A property without a proof has a line with the reason above it, and is then expected to fail there. `property.PROGRAM.none` stands for a program without properties; the reason is in `checked/properties/without.list` |
| `wrong.MODULE`, `changed.MODULE` | Would the properties notice a mistake? `wrong` tests them on the wrong versions of a program in `checked/properties/wrong/`. `changed` changes each function at one to three small inputs. If no property has to notice a change, the reason is in its line, or in a line `-- free:` of the module of properties |
| `check.bite`, `fault.properties`, `fault.verdicts` | Would the tests of the properties detect a false one, is nothing reported as proved that is not, and does nothing pass that was not tried, for example where a run crashes? |
| `check.hands`, `check.leftOpen` | Does the tool that inserts a hand file into the printed file put it into the right place? Does the printed file have a hole for a function that is passed on and may have no value, and not a text that AnTT refuses? |
| `law` | Do the pure parts of the test program have the properties in `tests/Laws.hs`? |

**What to run after a change:**

| Change | Run |
|---|---|
| `trusted/Link.hs` | `t check.linktest check.Linking fault.linker proof.linker`. The linker is also a program with theorems |
| `trusted/PrintCore.hs` | `t check loop fault.printer`, and then `python3 loop/reach.py`: its table, `$MADE/loop/reach/table.md`, lists the cases of the plugin, the rows and the cuts whose loss neither a test in `checked/tests/` nor a function of the kind `loop` notices |
| `trusted/primitives.rows`, `trusted/Primitives.hs`, `trusted/cuts.core` | the same, and see the sections below |
| `trusted/Core.antt`, `Machine.antt` or `Int64.antt` | `t check proof loop fault.machine`. Make the same change in the Haskell file of this name in `checked/machine/`, and in the second version of the machine, `checked/tree/Run.antt`, with its proof in `Sound.antt` |
| a hand file | `./make.sh trees`, then `t proof.TREE` |
| `checked/library/`, or a script in `checked/` | `t check proof loop fault.trees fault.steps` |
| a program in `checked/programs/` that has properties | for `Tree.hs`: `t property.Tree wrong.Tree changed.Tree`, and `t proof.treeprops`, all in lower case, if `checked/proofs.list` has such a line. For `Gcd`, `Move` and `Puzzle` the module of properties has another name, which `checked/properties/of.sh` lists |
| `checked/properties.sh`, a script in `checked/properties/`, or its folder `harness/` | `t check.bite property wrong changed fault.properties fault.verdicts fault.trees proof.orderprops` |
| a script in `loop/` | `t loop check.loopFill check.loopPay`, and `python3 loop/faults.py` |
| `tests/` | `t law fault.tests fault.steps fault.verdicts` |
| `make.sh`, `checked/prove.sh`, `checked/on` | `rm $MADE/stamps/*`, since otherwise no step runs again, then `t fault.steps make proof fault.trees loop` |
| anything, before you publish it | `t ci` |

A program that you start yourself, such as one with a planted fault, can use memory without limit. `checked/on COMMAND...` runs it on `CPUS` and with the limit of `MEMORY`.

## A new program with a proof
1. Put it into `checked/programs/Mine.hs`. The functions that you want theorems for have to be exported.
2. Run `checked/start.sh $MADE/trees/mine checked/programs/Mine.hs NAME...`. It lists the functions that need a hand file, each one before the functions that call it. It exits without an error even if it prints `REFUSED`.
3. Write the hand files `checked/proofs/mine/NAME.antt`, as METHOD.md says. The first line is `-- by hand: NAME`. `checked/put.sh $MADE/trees/mine checked/proofs/mine` puts them into the printed files, and stops if there is no place for a part or if AnTT rejects the result.
4. Add the line `mine Mine NAME...` to `checked/proofs.list`. From now on `make.sh` makes the tree, and `t proof.mine` tests it. If the test reports that a theorem has no case, write arguments for one into `checked/cases.list`, as METHOD.md describes.
5. To compare a plain function with GHC, write the arguments of some calls into `checked/inputs/NAME`, one call on each line, in Haskell. Then add the line `NAME | ^NAME: 12 inputs, 0 different, 0 outside | checked/compare.sh $MADE/trees/mine checked/programs/Mine.hs NAME checked/inputs/NAME` to `checked/checks.list`, with the number of your inputs. The first word is the name of the test, and *outside* is the number of inputs that the condition of the hand file excludes.
6. Write its properties, `checked/properties/MineProps.hs`, and wrong versions, `checked/properties/wrong/Mine.txt`, as METHOD.md describes under *Properties*: they are written before the program, by somebody who has not seen it. A program without properties needs a line with the reason in `checked/properties/without.list`, or `t property` is red; one with properties but no wrong versions needs it in `checked/properties/wrong/without.list`, or `t wrong` is red.

## An operation that is built into GHC
When the linker stops at `a primitive operation without a meaning`, the operation has no row in `trusted/primitives.rows`. A row has a scheme, the names of operations, and a hash of the text that GHC's table `primops.txt.pp` has for them.
1. If a scheme fits, add the name to its row. If none does, write a new scheme, as a case of the function `meaning` in `trusted/Primitives.hs`, and a row with an empty hash. A scheme makes the definition from the type of the operation.
2. Run `./make.sh tools primitives check`. It stops at the row, since its text has not been read yet. Read the entry in the table, and what GHC's code generator does, in `compiler/GHC/StgToCmm/Prim.hs`.
3. Run `./make.sh accept 'SCHEME'`, with the scheme exactly as in the row. This writes the hash.
4. Run `t check.Prims`. The expressions for the new operation are generated from its type. The expected number of tests is in the line `Prims` of `checked/checks.list`, and for a shift also in the line `bounds`; change it there.

An operation on a type that the machine does not have, such as `Double#`, needs more: a new kind of value in the machine, a form in the plugin, a type in `checked/tree/Types.antt` and `Related.antt`, and the proof in `Sound.antt`.

**A cut** is added in the same way: a line in `trusted/cuts.core`, `./make.sh check`, `./make.sh accept NAME` with the name as it is in the message, some expressions in `checked/tests/Cuts.hs`, and the numbers in the line `Cuts` of `checked/checks.list`.

## A hand file for a loop of GHC's library
1. Take a program that uses the loop, or write a small one, and make its tree. The list of `start.sh` has the name of the loop, for example ``List`reverse``: the module without `GHC.Internal.`, a backquote, and the name.
2. Write the hand file beside those of the program. Its first line is ``-- by hand: List`reverse``. Do not write a type into it, so that it fits every use.
3. When `put.sh` accepts it, move it to `checked/library/`. From then on it serves every program that reaches the loop. A loop with a class constraint has to be in `checked/library/` from the start.
4. Keep a program in `checked/proofs.list` that reaches the loop. Otherwise `./make.sh trees` stops and names the file, since nothing would prove it.

## After an update of GHC
**A new release.** Change the version in `ci/run.sh`, with the commit of the sources; in `cabal.project`; in `tested-with` of `prattle.cabal`, from which the workflow is generated, and in `.github/haskell-ci.patch`, whose context names the version; and in the lines of `tests/expected.tsv` that hold for the new version too. Then run `GHC=VERSION CI_DIR=/some/new/folder ci/run.sh smoke`.

**A tree that Hadrian has built** can be used as `GHC_TREE` as it is. It needs its submodule `nofib`, which GHC's build does not need: `git submodule update --init nofib` in that tree fetches it, and `git -C nofib checkout COMMIT`, with the commit that `ci/run.sh` names, selects the version that the survey reads. An older GHC, such as 9.14.2, refers to a nofib without the folder `nofib-common`. For a tree built by Hadrian, `make.sh` writes the commits of GHC and Rattle into the file `revisions`; for a release it writes them only into `MADE`.

`make.sh` stops where a handwritten definition may no longer fit, and prints which one:

| It stops at | What to do |
|---|---|
| `STOP: NAME: the original has changed`, with the old and the new text | Read both. If the meaning has changed, change the cut or the row. Then run `./make.sh accept NAME`; for a row, NAME is its scheme. |
| `STOP: NAME: GHC has no longer NAME` | Look for the new name. If a module moved, add a line to `trusted/moved.modules`. |
| a scheme that `does not fit the type`, or a row with `not one entry in primops.txt.pp` | Change the row. |
| `print.sh gives these constructors other fields` | Change the flags in `trusted/print.sh`. |
| `these modules should be printed` | GHC did not compile a module of its library here. `MADE/library.out` has its message. If the module can never be printed, name it in `library` in `make.sh`. |
| the plugin does not compile | A name in GHC that it uses has been removed or has moved. |
| the linker, at a name | Nothing defines the name here: it needs a row, a cut, or its module printed. The message says what calls it. |
| `the printed file has no place for: NAME`, or `AnTT refuses` | GHC's library defines a function differently, so its clause is different. Change the hand file until it fits. |
| `AnTT gave no answer` | A limit of memory or time was reached. Raise `MEMORY` or `SLOW`. |
| `from .. is not the version that the kit is for` | A program of nofib has changed. Use the nofib that `ci/run.sh` names, or change the hash in `checked/nofib.sh`. |

`./make.sh accept NAME` replaces the old hash by the new one. `./make.sh also NAME` adds the new hash to the old one, for a version of GHC that Prattle supports too. A hash shows only that GHC's text has been read, not that the handwritten definition is right.

A line `notice:` does not stop `make.sh`. It means that a text is the same, but something that it depends on is not. Read that, and run `t check.Prims check.Cuts`. Nothing else shows that an operation behaves differently while its entry in GHC's table is unchanged.

Finally run `t ci`. For a version without a table every failure is new, but failures in the first run of `loop` and `nofib` are marked as expected immediately, except a function that is `different`. Read the failures, and mark those that are right with `t expect VERSION NAME...`.

**After an update of Rattle** change its commit in `revisions`, which `ci/run.sh` reads, in the links of the README, and in THIRD-PARTY.md. If Rattle requires a different Rust, change `rust_hash` in `ci/run.sh`. Compare the files that [THIRD-PARTY.md](THIRD-PARTY.md) lists with the new ones.

## To AnTT and back
A fault in the plugin is in every statement, so no proof can show it. The tests `loop` compare with GHC instead. They take a Haskell function, have AnTT compute its clause, print the clause as Haskell, and have GHC run both on up to 1,600 generated arguments. A function for which both agree each time is called *closed*. A function is called *weaker* if the clause throws where GHC has a value. This is a comparison, not a proof.

`python3 loop/standing.py` does the same without the test program, and `python3 loop/standing.py Small` only for the files with this word in their name. `python3 loop/clauses.py 60 660` draws 60 functions of nofib that Prattle does not refuse, with the seed 660, and reports for how many of them AnTT computes the clauses; `t nofib` has to run before it.

## The workflow on GitHub
[haskell-ci](https://github.com/haskell-CI/haskell-ci) generates `.github/workflows/haskell-ci.yml` from `prattle.cabal`, `cabal.project`, `cabal.haskell-ci` and `.github/haskell-ci.patch`. Do not edit it: the next `haskell-ci regenerate` would silently remove the change.
- **The versions of GHC** are those of `tested-with` in `prattle.cabal`. 9.12.5 is included beside 9.14.2 so that Prattle does not come to depend on one version. haskell-ci does not support 9.12.5 yet and silently leaves it out, so the patch adds its job. A haskell-ci that supports it will stop at the patch; then the job has to be removed from the patch. The results for a version are in `tests/`, in a folder with its number; a version without a folder has no recorded results.
- **The rest** is partly in fields of `cabal.haskell-ci`, such as the Ubuntu packages and the time limit, and partly in the patch: the job for 9.12.5, when the workflow runs, the caches, the call of `ci/run.sh`, and the results to download. To change the patch, remove the line `github-patches` from a copy of `cabal.haskell-ci`, and generate the plain workflow with that copy. Edit a copy of the result, and generate the patch from the two with `diff -U5`, with the paths `a/.github/workflows/haskell-ci.yml` and `b/.github/workflows/haskell-ci.yml`. With only three lines of context, the patch would still apply once haskell-ci supports 9.12.5, and there would be two jobs for it.

Then run `haskell-ci regenerate` twice. Both runs have to give the same file.

## What no test notices
After a change these places have to be read:
- **The language of a library module,** in `trusted/print.sh`. The script takes it from the cabal file of the library, and nothing compares it with GHC's build.
- **The cuts that deliberately say less than GHC:** `generalCategory`, which always throws here, and those that build an exception.
- **A call of C** that the plugin would print as an exception. The plugin refuses such calls; when we changed this as an experiment, no test failed.
- **A cut** that is wrong at values that `checked/tests/Cuts.hs` does not have.
- **What a name in a statement stands for,** such as the plain function or its condition. The tests state the theorem of each name in `checked/proofs.list` again, and compare a handwritten statement listed there with `checked/statements.record`, but only by its text.
- **Any other theorem in a hand file,** such as `sums-always` in `checked/proofs/sums/SumsFinal.antt`, that has been removed or has one more premise; and a name that has been removed from a line of `checked/proofs.list`.
- **The order in which the arguments of an operation on `Int#` are evaluated.** For some programs it differs from the order in GHC. GHC has no fixed order either, the value is the same where there is one, and no theorem says that something throws.
