# Programs in Rattle that do what GHC's Core of a Haskell prototype does

A person writes a prototype in Haskell, `prototype :: [Word8] -> ([Word8], Word8)`, from the bytes of the input to the bytes of the output and the exit status. The kit proves what GHC's Core of it computes. This folder has the same program in Rattle, whose `main` promises to do what that Core does. Rattle's compiler writes an executable only after it has proved the promise. So its verdict joins the two.

**What a verdict says** of each run that exits:

- If all reads and writes succeeded, all of the input was read, and GHC's Core on it reaches the bytes written and the exit status.
- If one failed, the status is the one that `main` names.

**What there is:** four programs, `sums`, `loan`, `payslip` and `waterbill`, and one function, `fill`. The `main.rt` of `fill` has a function with a similar contract, on its arguments and its result, and a `main` that uses it once, so that the function goes through the same last step as a program.

**What counts as compiled:** only what is proved in both halves: `sums`, `loan` and `fill`. For `payslip` and `waterbill` one step of the Haskell half is [tested and not proved](#not-proved). Compiling is a side effect of the main task: the more Haskell the proofs cover, the more can be compiled. No translator without proofs is planned.

| You want to | Go to |
|---|---|
| get the verdicts | [What it needs](#what-it-needs), then [The one command](#the-one-command) |
| know why it stopped | [Where it stops](#where-it-stops) |
| judge what a verdict means | [What a person reads](#what-a-person-reads), [What you have to trust](#what-you-have-to-trust), [Not proved](#not-proved) |
| add a program | [A sixth program](#a-sixth-program) |

## What it needs

- **The environment** of [DEVELOPING.md](../DEVELOPING.md), and what `make.sh` makes.
- **Rattle's compiler,** built from its sources by `bootstrap.sh` there, which takes 5.4 hours on five CPUs. `RATTLE_SOURCE` is the folder `rattle/` in which it was built, and `RATTLE_BINARY` the compiler, by default `build/rattle` in it.
- **Its library, proved:** `rattle/compiler.sh library`, run once, takes 20 to 40 minutes of CPU and 7 GiB of memory, and writes into `RATTLE_LIB`: 7 GB of disk, of which the folders `NAME.cache` can be deleted afterwards.
- **For a verdict** half a minute to two minutes of CPU and 1 GiB. The compiler also reserves 9 GiB of address space, so a lower limit on that stops it.

So none of this runs on GitHub's machines, nor in the tests of the kit.

## The one command

```
rattle/prove.sh            # all five, about four minutes on one CPU
rattle/prove.sh loan
```

The last line for each program is one of these:

- `loan: VERDICT: each run of .. that exits, and whose reads and writes succeed, does what GHC's Core of prototype in LoanProgram.hs evaluates to`
- `loan: NO VERDICT, at STEP: ..`, with the place.

The command never relies on what an earlier run left: it begins with an empty folder, and stops where a tree or a library is not made from the current texts.

### Where it stops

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

**What to do:**

- *After a stop at `tree`* run `./make.sh trees`, then `prove.sh` again. Even a new comment in the Haskell causes this stop, though GHC's Core stays the same: the tree is identified by the hash of the text, and `./make.sh trees` makes it again.
- *After a stop at `made`* run `./make.sh`, which makes the trees too, then `prove.sh` again.
- *Either way* there are two outcomes. The kit refuses the tree, since the plain function is no longer what the Core computes; or the tree is right, and the compiler checks the Rattle source against it.
- *After a stop at `promise`* read the text and accept it, see [below](#to-say-that-you-have-read-them); if the message is `these files changed while this ran`, run `prove.sh` again.

**`rattle/faults.sh PROGRAM`** plants such changes in a copy of the kit and checks that each is detected. A stop at another step or with a different message counts as a failure, and so does the refusal of a harmless change.

```
rattle/faults.sh PROGRAM        # the changes of faults.list
rattle/faults.sh loan remade    # those for which it makes a tree
rattle/faults.sh sums library   # one in Rattle's text
```

## What a person reads

To know what the verdict on `loan` means:

1. **The Haskell,** `checked/programs/LoanProgram.hs` and `Loan.hs`. The verdict is about the current text of these files, so `promises.record` has no line for them.
2. **What the program promises,** `crates/loan/main.rt`:
   - at its end `ExitsWith`;
   - at each moment before that `OnCourse`: that it only reads its input and writes its output, and that it either has written nothing yet or has read everything and written a prefix of a right output;
   - `never_panics`; and that `run` is `total`.
3. **`shell/specs/Lib.antt`,** which defines `Says` and `ExitsWith`.
4. **Of the kit,** `checked/tree/Final.antt` under *what an observer sees of a value*, `Arrives` in `checked/tree/Rules.antt`, and the machine: `Core.antt`, `Machine.antt` and `Int64.antt` in `trusted/`.
5. **Of Rattle,** the specifications of system calls: `examples/zlib/cli/specs/Filter.antt` and `library/std/specs/System/Io.antt`.

No plain function and no proof is on this list.

For `fill` the list is: `Fill.hs`; `main.rt` and `specs/Lib.antt` in `crates/fill/`; of the kit `rel` in `Related.antt`, `nat` and `list` in `Types.antt`, `of`, `with` and what `rel` uses in `Rules.antt`, and the machine.

### To say that you have read them

`rattle/prove.sh loan accept` records this in `promises.record`. It prints which texts are new or have changed. `prove.sh` stops at `promise` with the same messages until you have accepted these texts, and also at a superfluous line.

**What the record contains:**

- A line with a hash for each text under 2 to 5, and for each text on which these depend: what they import from `checked/tree/`, such as `Types.antt` and `Outcome.antt`.
- The same for everything else that [you have to trust in the kit](../LIMITS.md#what-you-have-to-trust-in-detail): the rest of `trusted/`, `checked/core.sh` with the flags for GHC, and `PrintFields.hs`.
- For `payslip` and `waterbill` the test of the step that is not proved, `checked/versions/readTime.hs` and `waterBill.hs`.
- One line for Rattle's compiler, its logic and its library, so that a rebuilt compiler has to be accepted again.
- A last line, without a hash. It names the function, its Haskell files and the version of GHC, and what is in brackets in the last line of `prove.sh`: what is tested and not proved, or a condition on GHC on which the kit's theorem depends.

**Eight characters to keep.** Any person or LLM that changes a text can also run `accept`. So the last line of `prove.sh`, and the first one of `accept`, has the word `texts` and eight characters. They identify all these texts, and the Haskell files too. Write them down when you have read the texts: as long as they are the same, none of these texts has changed, whoever has run `accept` since.

**How the list is found.** The list of the texts under 2 to 5 is not maintained by hand: `texts.py` begins with `main.rt` and follows the imports of what is a statement.

- It stops at a text of Rattle, since what that text imports is covered by the one line for Rattle.
- If `main.rt` has a type of one of the crates here, the `src/` of that crate is on the list too, since the *model* of the type, which stands for a value in a contract, and its invariant determine what the promise means.
- It goes by names and does not parse the languages. In doubt it lists a text too many, such as `Run.antt` for `fill`, and it refuses a `main.rt` that includes another file by its path.

## What you have to trust

- **Of the kit,** what its [README](../README.md#what-you-have-to-trust) lists: `trusted/`, the words of the statement, and GHC up to its Core. The compiler checks the kit's proofs again, and refuses an axiom or a hole.
- **Of Rattle,** whose texts and compiler have one line in `promises.record`, according to its `docs/THREAT_MODEL.md`:
  - AnTT with its cache;
  - the front end, from the text and the contracts to MIR, the program form that the compiler's theorems are about;
  - the definitions of MIR and of a verdict, and the contracts of the standard library;
  - the models of x86 and Linux;
  - the driver, and the built compiler, with the libraries that it links.

  That page also says what it assumes about the machine on which the program runs, such as its processor and its version of Linux.
- **The scripts here,** which replace Rattle's Bazel rules; `make.sh`; and those in `checked/` that they call, such as `from.sh`, `project.sh`, `shapes.py` and `tested.sh`, and `codes.py`, which with `make.sh` determines whether the last line has a condition on GHC. None of these is recorded, except for `checked/core.sh`.

**What Rattle's library leaves out.** It is proved except for twelve modules, listed as `left_out` in `compiler.sh`, which Rattle's authors leave out too. A program that needs one of them gets no verdict. None of the five does. The modules contain:

- `downcast` for an error and for a `Box`, an `Rc` or an `Arc` of a `dyn`, and an `Rc` or an `Arc` of a `dyn` where another trait or a method takes it;
- `take` and `drop` of `ManuallyDrop`;
- memory that need not contain a valid value yet, as from `MaybeUninit::zeroed`, `Box::new_uninit` or `spare_capacity_mut` of a `Vec`;
- `as_mut_vec` of a `String`, and `align_to` of a slice.

## Not proved

- **That a run terminates.** It is proved that `run` terminates for each input, as `total` in `main.rt` says. But an infinite input is read forever, and a system call may block.
- **That there is enough memory.** A program that has too little memory, also for its stack, is ended by a signal, and the verdict says nothing about such a run. `prove.sh` runs each executable once, on the small input of `examples.list`.
- **That an executable made by GHC does the same.** This is tested.
- **That a second version does the same as the first:** for `payslip` the second version of `readTime`, for `waterbill` that of `waterBill`; the theorems are about these second versions. `prove.sh` tests it.

The program's half is accepted only by the AnTT in Rattle's compiler; the kit's half, by `checked/prove.sh`, also by the second kernel.

## The tests

`rattle/test.sh sums loan payslip waterbill` tests the proved executables:

- against GHC's program, on edge cases and randomly generated inputs;
- with the properties that the customer wrote, `checked/properties/MODULEProps.hs`. They are about `prototype` of the program's MODULE, or about a function of a module below it. In that case `tests/PROGRAM/in/MODULE.hs` defines that function by the executable, as in `tests/waterbill/in/WaterBill.hs`. Without any properties this step fails;
- at the limits of the shell.

The theorem covers most of that. The tests are for what it depends on, and for what it does not say:

- With a full disk, a closed pipe or an input that cannot be read, the status is the promised one.
- An input of 600,000 bytes is processed correctly, also with 768 MiB of address space. With 64 MiB a signal ended the program in a manual test.

The executable of `fill` is one use of it, which `prove.sh` runs, and it is not compared with GHC's here.

## A sixth program

### What to write

1. **Its tree** in the kit, as for any whole prototype ([METHOD.md](../checked/METHOD.md#a-whole-prototype)). Its plain functions are in one handwritten module, such as `checked/proofs/loanprogram/Shared.antt`.
2. **Its crate** in `crates/`:
   - `src/lib.rt` with `run`;
   - `specs/Lib.antt`, which takes the plain functions from the tree, `pub from Deep.Shared use ..`;
   - `proofs/`;
   - `main.rt`, copied from `loan`, with the name of its crate and the status after a failed call, which is in the constant and in the contract.
3. **A row** in `programs.list`, and a line in `examples.list`, with the result of the Haskell on one small input.
4. **For the tests,** `tests/PROGRAM/Inputs.hs`; and where the properties are about a function below `prototype`, a replacement for its module, see [The tests](#the-tests).
5. **`rattle/prove.sh PROGRAM accept`,** which prints what you have to have read. A line of `promises.record` with the same hash as one of another program is for the same text: if you have read it there you need not read it again, and `accept` names that program.

### How to go about it

- **Before you prove anything,** build the program without any proof by `rattle/prove.sh PROGRAM plain`, in seconds, and compare it with the Haskell. This needs no tree, and proves nothing.
- **While you write the proofs,** `rattle/prove.sh PROGRAM trial CRATE` shows in seconds which goals are open. It needs the logic that a run of `prove.sh` left, even one that stopped. It makes the contracts of the crates below again from their texts, so a crate can be tried before the ones below it are proved.
- **The proof of `main.rt`,** `shell/proofs/`, is the same for each program. For a function it is a separate one, `main.antt` beside its `main.rt`.
- **A type of yours with an invariant and a *model*,** described in Rattle's guide under *Invariants and models*, keeps its fields out of all contracts above it: for instance, the digits of a type for whole numbers.
- **What crates share.** A crate cannot import the `proofs/` of another, only its `lemmas/`.
  - `crates/digits/lemmas/` has those on decimal digits, which `loan` and `payslip` share. A program that uses `digits` has a module `Decimal` in its tree.
  - `crates/numbers`, which `waterbill` uses, has a type with a model, for whole numbers without a bound: its contracts are about the numbers, and only `with_digit`, with which a program reads a number, is also about one digit.
- **Plain functions that are in the hand files of single functions,** such as those of `sums` and `fill`, are opaque to the tactic: each goal that needs one opens it with `unfolding`, as in `crates/sums/proofs/Lib.antt`.
