# What has been proved and tested, in figures

[The README](README.md) has the main figures. This page has all of them, with what each counts and where its data are.

**The basis of the figures.** All are for GHC 9.14.2. The test program writes into `tests/9.14.2/` when each test last passed and last failed. In this repository that folder has the results of the project's runs; on your machine each run writes there what it has tested.

**GHC 9.12.5.** The results for this version, with the same hand files, are in `tests/9.12.5/`. They come from GitHub's job, except for four tests of the tier `full`, which have the results of earlier runs of the project. Each test that has a result in both folders passes in both or fails in both, except for four functions of nofib and one of `checked/tests/Traps.hs`, which Prattle refuses with GHC 9.14.2 only, the property `p_farBack` of `ZlibProps.hs`, which it refuses with GHC 9.12.5 only, and two cases in `liquid-planted.tsv`, whose last run with GHC 9.14.2 did not have the downloads that they need.

## Proofs

### What a function computes

There are such theorems about functions of 56 Haskell programs, most of them a single module. `checked/proofs.list` names them, and `tests/9.14.2/proof.tsv` has the results.

| Programs | The status of their theorems |
|---|---|
| 43 | They have no gap, in the sense below. In 11 of these programs some theorem has a [condition on the arguments](#on-which-conditions) or a `partial` plain function, which is not a gap. |
| 10 | For some function no spec says what it should do, so its theorem says only what the Core does. In four of these programs a script wrote all of the proofs. |
| 1 | A theorem holds only under a condition on GHC. |
| 1 | The theorem holds only if six other claims do, and these are not proved: `Zlib.hs`, see below. |
| 1 | A step is only tested: `WaterBillProgram.hs`. A function that it calls is proved in a second version, since Prattle does not support the first; that both do the same is tested and not proved. |

**How large they are,** in lines that are neither empty nor only a comment, counted on 2026-12-29 over the module that `checked/proofs.list` names and the modules of the program that it imports:

- Half of the programs have at most 17 lines, 26 have at most 15, and 41 at most 25.
- Seven have more than 100. In `Receipt.hs` (143), `Cribbage.hs` (111) and `DriverDay.hs` (110) no spec says what some function should do. In `Zlib.hs` (207) one loop is proved, under premises, and in the linker (147) two small functions. The copy of the machine has 250 and `LoanProgram.hs` 132. The linker, the copy and `LoanProgram.hs` have no gap.

**Where they come from:** 45 were written for this repository, eight are cut from examples of Liquid Haskell, two are parts of Prattle, and `Zlib.hs` is adapted from a specification in Rattle, see [THIRD-PARTY.md](THIRD-PARTY.md).

**Without a gap** means all of this:

1. No part of the proof is left open.
2. Both kernels of AnTT accept it and report no assumption.
3. The plain function was written by hand. An instance that Prattle generated from the Core does not count here, so a wrong `==` could be on both sides of a theorem without a gap; `checked/prove.sh` names it in a separate line.
4. No condition on GHC is left.
5. No step is only tested.
6. The theorem has only premises about the arguments, as in the example of the README. Such a premise can exclude arguments at which the function has a value, even if the only reason is that this made the proof easier. This does not count as a gap; [below](#on-which-conditions) is how often it happens.
7. These premises can be satisfied: for each theorem AnTT has checked one case, that is, arguments for which all premises hold at once. A theorem without such a case would be true and say nothing.

**What the programs are:**

- **Whole prototypes:** four programs in `checked/programs/` have a theorem about a function from the bytes of the input to the bytes of the output and the exit status. It assumes only that the input consists of bytes, and treats it as a list that is evaluated to its end.
  - `Sums.hs`, a small example;
  - `LoanProgram.hs`, which says how much of a salary to hold back for a student loan;
  - `PayslipProgram.hs`, which makes a payslip from the hours worked;
  - `WaterBillProgram.hs`, which divides the water bill of a garden among its plots.
- **Parts of Prattle:** two small functions of its linker, and a copy of the trusted machine in Haskell.
- **Examples of Liquid Haskell:** eight programs, see [below](#eight-that-are-proved).
- **The program with premises:** `checked/programs/Zlib.hs`, a decoder for the zlib format. The theorem is about its loop `symbols`. It has six more premises: each says that a function which the loop calls computes its plain function. They are not proved here for this program.

### On which conditions

`checked/proofs.list` names 238 functions of the 56 programs, each counted once. Two of these are from Prattle's linker, 24 from its copy of the machine, and 15 are in the modules `..Sides.hs`, which state laws. The handwritten statements, which are in that list after a `#`, are not counted here. `checked/definitions.record` says where the theorem of each holds, except for `symbols`, and `checked/prove.sh` prints it.

| Functions | Where the theorem holds |
|---|---|
| 216 | for all finite, fully defined arguments. `onlyIf` returns a list of functions, and its theorem says nothing where they throw |
| 18 | where a condition holds that is not always true |
| 3 | where the plain function, which is declared `partial`, gives a value: `total` and `less` in `Numbers.hs`, and `times` in `Handed.hs` |
| 1 | only if six other claims hold: `symbols` in `Zlib.hs`, see above |

**What the 18 conditions exclude.** AnTT accepts a condition that is too narrow. So the step `ok` of the tests takes the calls that a script has generated at random, and looks for those at which GHC has a value and the condition does not hold. It finds some for seven functions, and `tests/outside.tsv` has their number and the reason:

- `part` in `Bits.hs`: the condition requires the position of the byte to be below 10^12, which according to the comment beside it is only enough for the proof.
- `ack` in `Ackermann.hs`, and the two sides of the law about it: the condition requires both numbers to be at least 0, like the type that Liquid Haskell gives `ack`, and its value to be below 2^63.
- `best` in `Again.hs`: the condition requires an element in each list, and `best [] []` has a value.
- `lbalS` in `RBTree_height.hs`: the condition requires a black tree on the right, as in each call from `append`.
- `all_` in `Steps.hs`: the condition requires that each step leave less than it was given, since otherwise the function may run forever.

For ten others it finds none. It does not check `firstAbove`, whose argument is a list that may be infinite. The reasons for these eleven conditions:

- the function, or a part of its result, throws elsewhere: `circled`, `share`, `butLast`, `lessNatural`, `lengths`, and `modulo`, `floor_quot` and `floor_rem` of the machine;
- the function does not terminate elsewhere: `walk`, `stepped` and `firstAbove`.

The step does not check calls with an undefined part, or with a generated function.

### What the proofs cost

Lines that are empty or only a comment are not counted, and imported modules of the program are included. The count is of 2026-12-29.

| Haskell | Lines | What is proved | Lines of AnTT by hand | By hand per line of Haskell |
|---|---|---|---|---|
| `insert` in `Tree.hs` | 6 | it computes its plain function | 9, of which 2 are the plain function | 1.5 |
| `TreeProps.hs`, the three properties of `Tree.hs` | 25 | none of them gives `No` | 106, besides those about `Tree.hs` | 4.2 |
| `LoanProgram.hs` with `Loan.hs` | 132 | the whole program computes its plain function | 466 | 3.5 |
| `PayslipProgram.hs` with `Payslip.hs` | 96 | the same | 735 | 7.7 |
| `WaterBillProgram.hs` with `WaterBill.hs` | 100 | the same, with one step only tested | 914 | 9.1 |

- **Shared by all programs:** 3,159 lines in `checked/tree/`, about the machine and the relation, and 1,235 in `checked/library/`, about loops of GHC's library.
- **The Rattle half of the loan program:** 209 lines of Rattle and 423 of AnTT, and a small library that it shares with the payslip.
- **Computing time:** at first about an hour and a half on two CPUs for all proofs of the Haskell half; later runs repeat only what has changed.
- **Not recorded:** the hours or the money that the proofs took, and what the proofs found.

### Properties

AnTT has proved 94 of the 313 properties of the example programs (30%), in 20 of 49 modules of properties. The properties are in `checked/properties/`, and the results in `tests/9.14.2/proof.tsv`.

- Three of the proved ones hold only for an order that satisfies the laws of `Ord`.
- A property without a proof has the reason in a line above it, often that a proof has not been attempted yet.
- Three of those without a proof are false: they use the `length` of a list and fail from 2^63 elements on, which no test can show and no run will reach.

## Prattle against GHC

These figures are the evidence that the machine evaluates Core as GHC does. Nothing in this part is a proof. The theorems are about the call-by-name machine. That it agrees with a machine with sharing is [proved](checked/old/README.md#need) for one written in AnTT; the one that the script below runs is written in Haskell.

| What was counted | Result | Where to look |
|---|---|---|
| Functions and constants of 237 Haskell modules, most of them small tests or parts of Prattle, for which the machine was compared with GHC on calls that a script generates at random | 2,801 of 3,158 (89%) gave GHC's value each time. Of the others only two have a different value; they are there to show a condition on GHC. Each has its reason, such as that both sides throw at every call | `tests/9.14.2/run.tsv`, `tests/expected.tsv` |
| Worked examples from the documentation of GHC's library, for 79 modules, which the machine computes | 709 of 1,148 (62%) gave GHC's value, and none a different one; two thirds of the others need a module that Prattle does not print | `checked/manual/`, `tests/9.14.2/run.tsv` |
| Programs of GHC's testsuite whose `main` writes on the machine what GHC's file says | 584 of 1,408 (41%), with a small model of `IO` that no theorem uses; the message of an uncaught exception is not compared. Most of the others reach something that has no meaning here, such as a mutable variable or an array; none prints a value that GHC excludes | [`ghc-tests/`](ghc-tests/README.md), `tests/9.14.2/ghc-tests.tsv` |
| Haskell functions that were turned into AnTT and back into Haskell, with nothing written by hand | 190 of 221 (86%) | `tests/9.14.2/loop.tsv` |
| Checks. Most of them run the machine or a plain function and GHC on the same inputs | one is expected to fail, `reached` | `checked/checks.list`, `tests/9.14.2/check.tsv`, and for the reason `tests/expected.tsv` |

**The comparison on random calls,** `checked/run.py`, uses GHC's code at `-O0` and at `-O1`, and runs the machine with sharing and by name. A run by name may take too long, which does not count as a difference. A run of this script prints how many values were compared by name too, but the tables do not keep that number, and it has not been added up. Of the 357 functions and constants without a pass:

- 103 throw at every call, in GHC and on the machine, so no value is compared;
- 64 are lists of calls for which GHC promises nothing, such as an unchecked division by 0: the machine must have no value there, which other tests check;
- for 80 the script cannot generate values for the type of an argument;
- 41 reach something that Prattle refuses;
- 11 have no call that finishes in time and has a short text;
- for four, too few calls are compared;
- 54 have a separate line in `tests/expected.tsv`: mostly because too few calls terminate, or because the script generates no value of a type. Among them are the two with a different value, one because of a comparison of pointers and one because of characters above 0x10FFFF, and four that throw only on the machine, two because of the content of an exception and two because of bytes past the end of a literal, see [LIMITS.md](LIMITS.md#what-the-tests-would-not-notice).

`tests/9.14.2/run.tsv` has the reason for each, most of them in braces.

**The way back into Haskell** tests the plugin and the machine. Prattle prints the clause of a function as Haskell again, and GHC runs this and the original on up to 3,000 generated arguments, many of them small or equal to others. The figure counts the functions for which both gave the same result each time. Of the other 31:

- eight throw, or give nothing, at some argument where the original has a value; none gave a different value;
- for 12, the run of the machine or the clause is too long to show;
- for four, AnTT does not accept the clause;
- for six, GHC does not accept what was printed;
- one has a pattern for a number below 0, which Prattle does not support.

**The check `Fields`** is about a constructor with two strict fields. At `-O0`, GHC 9.14.2 evaluates the last field first, and the machine evaluates the first one first, as GHC 9.12.5 does. This matters only where both fields fail, since it decides which of the two failures comes first. No theorem says anything about that. The check permits this one difference and no other.

## How much of nofib Prattle accepts

Of the top-level functions and constants in 92 programs of nofib, GHC's benchmark programs, Prattle does not refuse 2,546 of 4,943 (52%). The survey is `loop/survey.py`, and its results are in `tests/9.14.2/nofib.tsv`.

**What the figure means.** The survey determines for each function what would stop Prattle, and proves nothing.

- That a function is not refused does not mean that its proof is easy, or that AnTT can compute its clause.
- A few of the functions never reach a value, so there is no theorem about them. The survey detects that only where it is visible in the text, as where each case of a function calls it again, and occasionally it classifies a terminating function as nonterminating.

**Which programs are in it.** The survey covers the three suites `imaginary`, `spectral` and `real`. The programs of nofib for the garbage collector and for parallelism, and `shootout`, are not in it. Four entries of the three suites are not among the 92 programs:

- `real/ben-raytrace` and `real/smallpt` import modules that are missing;
- `spectral/hartel`, a folder of programs that a translator generated, and `spectral/secretary`, which is not in nofib's list, are left out on purpose.

In 14 of the 92 programs no function is refused, except for those that do input and output, such as `main`. Most of these programs are small.

**The largest obstacles,** by the first reason that the table gives for a function:

- floating-point numbers;
- a data type that contains itself at other type arguments, which only two programs have;
- mutual recursion;
- `IO` and state;
- a loop of GHC's library for which no hand file has been written;
- a nonterminating function.

## Examples of Liquid Haskell

### Those that are tested

A script turns each of the examples of [Liquid Haskell](https://github.com/ucsd-progsys/liquidhaskell) and of papers about it into a property in the style of Prattle. The examples are in `liquid/`, and the results in `tests/9.14.2/liquid-property.tsv` and `tests/9.14.2/liquid-program.tsv`.

| Examples | Result |
|---|---|
| 3,134 that Liquid Haskell accepts | QuickCheck passes the property of 1,945 (62%), of 319 of these only at small numbers or values, since with larger ones the tests were too slow or seldom satisfied the premise |
| 446 that it rejects | a test refutes 250 (56%) |

- Each of the others has its reason, most often that the script has no rule for its form.
- On small arguments the machine gave GHC's value for 1,784, but for 26 of these what was run contains no function of the program.

### Eight that are proved

`checked/programs/` has them, cut out of the originals. The claims:

1. `++` of lists is associative.
2. `>>=` of lists is associative.
3. Two laws of `foldr`.
4. The code of a small compiler leaves the value of its expression on the stack.
5. What a list is after padding on the left.
6. Ackermann's function is increasing in its second argument.
7. The function that joins two red-black trees of the same black height gives a tree of that height, whether or not it has a red node below a red one.
8. The evidence that an insertion sort returns shows that its result is a permutation.

How they are proved:

- Two of these claims, on the compiler and on the trees, are proved as properties, and all but the one on the trees by a handwritten theorem.
- For a law with two sides the theorem says that GHC's Core of both reaches the same value, and for Ackermann's function that one value is less than the other. The sides are functions of a module `..Sides.hs`.
- Two of the theorems have a premise that the original lacks, since numbers wrap around in GHC but not in the logic of Liquid Haskell.
