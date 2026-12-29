# Programs in Rattle that do what GHC's Core of a Haskell prototype does

A person writes a prototype in Haskell, `prototype :: [Word8] -> ([Word8], Word8)`, from the bytes of the input to the bytes of the output and the exit status. The kit proves what GHC's Core of it evaluates to. This folder has the same program in Rattle, a language like Rust with contracts in AnTT, and its `main` promises the result of that Core. Rattle's compiler writes an executable only after it has proved the promise. So its verdict combines the two, and says of each run that exits: if all reads and writes succeeded, all of the input was read, and GHC's Core on it evaluates to the bytes written and to the exit status; and if one failed, the status is the one that `main` names.

There are four programs, `sums`, `loan`, `payslip` and `waterbill`, and one function, `fill`. The `main.rt` of `fill` has a function with a similar contract, about its arguments and its result, and a `main` that uses it once, so that the function goes through the same last step as a program.

## The one command

```
rattle/prove.sh            # all five, about four minutes on one CPU
rattle/prove.sh loan
```

It needs the environment of [DEVELOPING.md](../DEVELOPING.md), what `make.sh` makes, and three more things, see *What it needs*. The last line for each program is `loan: VERDICT: each run of .. that exits, and whose reads and writes succeed, does what GHC's Core of prototype in LoanProgram.hs comes to`, or `loan: NO VERDICT, at STEP: ..` with the place. It never relies on the results of an earlier run: it begins with an empty folder, and stops if a tree or a library was not made from the current files.

In the terms of the compiler a *goal* is what a contract requires at one place of the text, and the *tactic* is AnTT's search for its proof.

| What was changed | Where it stops, and with which message |
|---|---|
| the Haskell, such as `Loan.hs` | `tree`: `Loan.hs has changed since the tree was made` |
| a handwritten text of the kit, such as `loanprogram/Shared.antt` | `tree`: `loanprogram/Shared.antt is a handwritten file that has changed ..` |
| a trusted file, such as `trusted/Machine.antt` | `tree`: `Machine.antt of the tree differs from trusted/Machine.antt` |
| the printer, the linker or a cut, also in `trusted/` | `made`: `the step plugin is out of date`, or `tools` for the linker, or `check` for a cut |
| the Rattle source, `crates/loan/src/lib.rt` | `theorem loan`: `` `read_loan` has goals that its tactic doesn't prove `` |
| the text of `main`, or its promise, `crates/loan/main.rt` | `theorem program`, with the goal: `main-returns`, `main-write_output-always` or `main-returns-else-read_input` |
| `run` in `lib.rt`, so that it may not terminate, or promises less | `theorem program`, with a goal of `run` in `main.rt` |
| a function without a body, an `extern`, instead of one that is proved, or a module that `left_out` in `compiler.sh` names | `verdict loan`: `which is foreign or which its crate's theorem leaves out` |
| the Rattle source, so that it needs more memory than there is on the input of `examples.list` | `run`: `so a signal ended it` |
| the promise, or the meaning of its words, made weaker so that the proof still holds | `promise`: `rattle/crates/loan/main.rt has changed`, or whichever text it is |
| a trusted file or `Final.antt`, and the tree made again | `promise`, with the name of that text |
| `make.sh`, a text in `trusted/`, `checked/` or `rattle/`, or one of Rattle's library, while the command runs | `promise`: `these files changed while this ran`, with the name of that text |
| Rattle's text, its compiler, or what its library leaves out | `library`; and after the library is proved again, `promise` |
| `tested readTime`, removed from `checked/proofs.list`, or its test, `checked/versions/readTime.hs`, changed so that it says less | `promise` |
| the Haskell and the plain function alike, and the tree made again | `theorem loan`: `` `read_loan` has goals .. ``, since the Rattle source has not been changed |

**After a stop at `tree`** run `./make.sh trees`, and after one at `made` run `./make.sh`, which makes the trees too; then run `prove.sh` again. Either the kit refuses the tree, since the Core no longer evaluates to the plain function, or the tree is right and the compiler checks the Rattle source against it. Even an added comment in the Haskell stops the command at `tree`, although GHC's Core stays the same: the tree is identified by the hash of the source, and `./make.sh trees` makes it again.

`rattle/faults.sh PROGRAM` plants such changes, those of `faults.list`, in a copy of the kit; `rattle/faults.sh loan remade` plants those for which it makes a tree, and `rattle/faults.sh sums library` plants one in Rattle's source. A stop at another step or with another message counts as a failure, and so does a harmless change that is refused.

## What a person reads

1. The Haskell, `checked/programs/LoanProgram.hs` and `Loan.hs`. The verdict is about the current content of these files, so they are not in the record.
2. What the program promises, `crates/loan/main.rt`: at its end `ExitsWith`; at each moment before that `OnCourse`, that it only reads its input and writes its output, and that it either has written nothing yet or has read everything and written the start of a correct output; `never_panics`; and that `run` is `total`.
3. `shell/specs/Lib.antt`, the words `Says` and `ExitsWith`.
4. In the kit, `checked/tree/Final.antt` under *what a person reads*, `Arrives` in `checked/tree/Rules.antt`, and the machine: `Core.antt`, `Machine.antt` and `Int64.antt` in `trusted/`.
5. In Rattle, the words for system calls: `examples/zlib/cli/specs/Filter.antt` and `library/std/specs/System/Io.antt`.

No plain function is on this list, and no proof. For `fill` the list is `Fill.hs`; `main.rt` and `specs/Lib.antt` in `crates/fill/`; in the kit `rel` in `Related.antt`, `nat` and `list` in `Types.antt`, `of`, `with` and what `rel` uses in `Rules.antt`, and the machine.

`rattle/prove.sh loan accept` records in `promises.record` that these files have been read. The record has a line with a hash for each file under 2 to 5, and for each file that these depend on: what they import from `checked/tree/`, such as `Types.antt` and `Outcome.antt`; of the other things that [the kit asks you to trust](../README.md#what-you-have-to-trust), the rest of `trusted/`, `checked/core.sh` with the flags for GHC, and `PrintFields.hs`; for `payslip` and `waterbill` the test of the step that is not proved, `checked/versions/readTime.hs` and `waterBill.hs`; and, in one line, Rattle's compiler, its logic and its library, so that a rebuilt compiler has to be accepted again. A last line, without a hash, names the function, its Haskell files and the version of GHC, and what is in brackets in the last line of `prove.sh`: what is tested and not proved, or a condition on GHC that the kit's theorem depends on. `accept` prints which files are new or changed, and `prove.sh` stops at `promise` with the same message until they are accepted. It also stops at a superfluous line.

Anyone who changes a file, a person or an LLM, can also run `accept`. Therefore the last line of `prove.sh`, and the first one of `accept`, has the word `texts` and eight characters. They stand for all these files, including the Haskell files. Write them down when you have read the files: as long as the characters are the same, nothing that you have read has changed, no matter who has run `accept` since then.

The list of the files under 2 to 5 is not maintained by hand: `texts.py` begins with `main.rt` and follows the imports of what is a statement. It stops at a file of Rattle, since what that one imports is covered by the one line for Rattle. If `main.rt` has a type of one of the crates here, that crate's `src/` is on the list too, since the meaning of the promise depends on the type's *model*, which is what a contract can refer to in a value, and on its invariant. The script goes by names and does not parse the languages: if it is not sure, it includes a file too many, such as `Run.antt` for `fill`, and it refuses a `main.rt` that includes another file by its path.

## A sixth program

- **Its tree** in the kit, as for any whole prototype ([METHOD.md](../checked/METHOD.md)). Its plain functions are in one handwritten module, like `checked/proofs/loanprogram/Shared.antt`.
- **Its crate** in `crates/`: `src/lib.rt` with `run`; `specs/Lib.antt`, which imports the plain functions from the tree, `pub from Deep.Shared use ..`; `proofs/`; and `main.rt`, copied from `loan`, with the name of its crate and the status after a failed call, which is both in the constant and in the contract.
- **A row** in `programs.list`; a line in `examples.list`, with the result of the Haskell on one small input; and `rattle/prove.sh PROGRAM accept`, which prints what you must have read. If a line of `promises.record` has the same hash as a line of another program, the file is the same: if you have read it there you need not read it again, and `accept` names that program.
- For the tests, `tests/PROGRAM/Inputs.hs`; and if the properties are about a function below `prototype`, a stand-in for its module, see *The tests*.

The proof of `main.rt`, `shell/proofs/`, is the same for each program. A function has a separate one, `main.antt` next to its `main.rt`. Before you prove anything, build the program without any proof by `rattle/prove.sh PROGRAM plain`, in seconds, and compare its runs with the Haskell; this needs no tree, and proves nothing. While you write the proofs, `rattle/prove.sh PROGRAM trial CRATE` shows in seconds which goals are open. It needs the logic left by a run of `prove.sh`, even one that stopped, and regenerates the contracts of the crates below from their sources, so a crate can be tried before the ones below it are proved. If you define a type with an invariant and a *model*, in that guide under *Invariants and models*, its fields do not appear in any contract above it: for instance, digits hidden in a type for whole numbers. A crate cannot import the `proofs/` of another, only its `lemmas/`: those on decimal digits, which `loan` and `payslip` share, are in `crates/digits/lemmas/`. `crates/numbers`, which `waterbill` uses, has such a type, for unbounded whole numbers: its contracts are about the numbers, and only that of `with_digit`, by which a program reads a number, is also about a digit. A program that uses `digits` has a module `Decimal` in its tree. The tactic does not unfold plain functions that are in the hand files of single functions, such as those of `sums` and `fill`: each goal that needs one opens it by `unfolding`, as in `crates/sums/proofs/Lib.antt`.

## The tests

`rattle/test.sh sums loan payslip waterbill` compares the proved executables with GHC's program: on edge cases and random inputs; with the properties that the customer wrote, `checked/properties/MODULEProps.hs`, about `prototype` of the program's MODULE, or about a function of a module below it, for which `tests/PROGRAM/in/MODULE.hs` then implements the function by calling the executable, as `tests/waterbill/in/WaterBill.hs` does; without any properties this step fails; and on edge cases of the shell. The theorem covers most of that. The tests are for what it relies on, and for what it does not say.

- With a full disk, a closed pipe or an input that cannot be read, the status is the promised one.
- An input of 600,000 bytes is processed, even with 768 MiB of address space. With 64 MiB a signal ended the program when we tried it manually.

The executable of `fill` is one use of it, which `prove.sh` runs, and it is not compared with GHC's here.

## What it needs

- **Rattle's compiler,** built from its sources by `bootstrap.sh` there, which takes 5.4 hours on five CPUs. `RATTLE_SOURCE` is the folder `rattle/` in which it was built, and `RATTLE_BINARY` the compiler, by default `build/rattle` in it.
- **Its library, proved:** `rattle/compiler.sh library`, run once, takes 20 to 40 minutes of CPU and 7 GiB of memory, and writes into `RATTLE_LIB`: 7 GB of disk, of which the folders `NAME.cache` can be deleted afterwards.
- For a verdict half a minute to two minutes of CPU and 1 GiB. The compiler also reserves 9 GiB of address space, so it fails under a lower limit.

So none of this runs on GitHub's machines, nor in the tests of the kit.

## What you have to trust

- **Of the kit,** what its [README](../README.md#what-you-have-to-trust) lists: `trusted/`, the words of the statement, and GHC up to its Core. The compiler checks the kit's proofs again, and refuses an axiom or a hole.
- **Of Rattle,** whose sources and compiler have one line in `promises.record`, according to its `docs/THREAT_MODEL.md`: AnTT with its cache; the front end, from the source and the contracts to MIR, the form of a program about which the compiler proves theorems; the definitions of MIR and of a verdict, and the contracts of the standard library; the models of x86 and Linux; the driver; the built compiler, with the libraries that it links. That page also says what it assumes about the machine on which the program runs, such as its processor and its version of Linux.
- **The scripts here,** which replace Rattle's Bazel rules, `make.sh`, and those in `checked/` that they call, such as `from.sh`, `project.sh`, `shapes.py` and `tested.sh`, and `codes.py`, which with `make.sh` determines whether the last line has a condition on GHC. None of them is in the record, except `checked/core.sh`.

Rattle's library is proved except for twelve modules, which Rattle's authors leave out too, `left_out` in `compiler.sh`: `downcast` for an error and for a `Box`, an `Rc` or an `Arc` of a `dyn`, and an `Rc` or an `Arc` of a `dyn` where another trait or a method takes it; `take` and `drop` of `ManuallyDrop`; uninitialized memory, as from `MaybeUninit::zeroed`, `Box::new_uninit` or `spare_capacity_mut` of a `Vec`; `as_mut_vec` of a `String`, and `align_to` of a slice. A program that needs one of them gets no verdict. None of the five does.

**Not proved** is that a run terminates or that the memory is enough. It is proved that `run` terminates for each input, as `total` in `main.rt` says; but an infinite input is read forever, and a system call may wait. A program that has too little memory, including its stack, is ended by a signal, and the verdict says nothing about such a run: `prove.sh` runs each executable once, on the small input of `examples.list`. It is also not proved that an executable made by GHC does the same; this is tested. Nor is it proved for `payslip` that the second version of `readTime`, and for `waterbill` that the second version of `waterBill`, which the theorems are about, does the same as the first: `prove.sh` tests that. The program's half is accepted only by the AnTT in Rattle's compiler; the kit's half, by `checked/prove.sh`, also by the second kernel.
