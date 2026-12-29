# Prattle

Prattle is for proving that a fast program in Rattle, a Rust-like language with proofs, gives the same result as a prototype in Haskell, and for proving what the prototype computes. A person writes the prototype, and an LLM or a person writes the Rattle program. The [proof about the Rattle program](#the-second-half-a-proved-executable) covers each run that exits, and whose reads and writes succeed.

Most of this repository is about what the prototype computes. The theorems say that a Haskell function computes a given mathematical function. They are about the Core that [GHC](https://gitlab.haskell.org/ghc/ghc/-/tree/4639fd4387874d24e236db0ed3ed9e8642455677) produces for the Haskell function, not its source text; the mathematical function is a total function in a proof assistant, which checks the proof.

Take `insert :: Natural -> Tree -> Tree`. Start an abstract machine for Core on the Core of `insert`, applied to any two thunks that evaluate to a number `x` and a finite tree `t`. The theorem says that the machine reaches a value after finitely many steps, and that this represents `insert x t`, computed in the proof assistant.

- **Which Core:** that of `-O0`, for GHC's library too, after the desugarer and the *simple optimiser*, a short pass of every optimisation level, with the types erased. Nothing is proved about GHC's executable, its time or memory.
- **Which arguments:** finite, fully defined data, with [two exceptions](#what-no-theorem-here-says). Internally, a function may use a prefix of an infinite list, as in `take 3 [1 ..]`.
- **On what condition:** some theorems hold only for certain arguments. Mostly the function throws or does not terminate on the others, but some [conditions](#the-condition-on-the-arguments) exclude more, at least one because this made the proof easier.
- **What is trusted:** GHC up to that Core; a printer and a linker of Core; the machine; the semantics of GHC's primitive operations; the proof assistant. That the machine evaluates Core as GHC does is tested and not proved.
- **How far it is:** there are theorems about 238 functions from 56 programs, half of which have at most 17 lines. For 43 programs these theorems have no *gap*: nothing is left open, assumed or only tested, there is no condition on GHC, and what each function should compute was written by hand. A condition on the arguments is not counted as a gap. Prattle refuses about half of the functions in GHC's benchmark programs.
- **What it costs:** from 1.5 to about 9 lines by hand per line of Haskell in the five cases counted, besides about 4,400 that all proofs share.

Claude Opus 5.6, an AI model made by Anthropic, wrote most of the code, the proofs and the texts in this repository, under the direction of Mikolaj Konarski. The proof assistant checks each proof, whoever wrote it, but not whether a statement says [what it should](#what-you-have-to-trust).

## An example

`checked/programs/Tree.hs` defines a search tree and a function that inserts a number:

```haskell
data Tree = Leaf | Node Tree Natural Tree

insert :: Natural -> Tree -> Tree
insert x Leaf = Node Leaf x Leaf
insert x t@(Node l y r)
  | x < y = Node (insert x l) y r
  | y < x = Node l y (insert x r)
  | otherwise = t
```

GHC's Core of `insert`, as `-ddump-ds` prints it, without the types:

```
insert
  = \ x ds ->
      case ds of {
        Leaf -> Node Leaf x Leaf;
        Node l y r ->
          case < $fOrdNatural x y of {
            False ->
              case < $fOrdNatural y x of {
                False -> ds;
                True -> Node l y (insert x r)
              };
            True -> Node (insert x l) y r
          }
      }
```

The theorem is about this Core and everything it reaches. For `<`, which GHC defines on arrays of words, Prattle has a handwritten definition, called a *cut*, which is [trusted](#what-you-have-to-trust).

### The theorem

The proof assistant is [AnTT](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/README.md), a predicative cubical type theory in the style of Agda. The *plain function*, with which the Haskell is compared, is written in it by hand; `cond` is *if*, and `ltb` is *less than*:

```
insert x leaf = node leaf x leaf
insert x (node l y r) = cond (ltb x y) (node (insert x l) y r) (cond (ltb y x) (node l y (insert x r)) (node l y r))
```

Prattle prints the theorem:

```
pub insert-machine : (x1 : ℕ) (x1_thunk : Thunk Name)
    → (rel nat).is x1 (of x1_thunk)
    → (x2 : Tree) (x2_thunk : Thunk Name) → (rel tree_ty).is x2 (of x2_thunk)
    → insert_ok (x1, (x2, tt)) ≡ true
    → (rel tree_ty).is
        (insert x1 x2)
        (with (with (of (delayed ∅ (program z`insert))) x1_thunk) x2_thunk)
```

| In the theorem | What it means |
|---|---|
| ``delayed ∅ (program z`insert)`` | the thunk of the printed Core of `insert`, in the empty environment |
| `of t`, `with c t` | start the machine on the thunk `t`; start it as `c` specifies, with `t` as one more argument on the stack |
| `(rel a).is x c` | started as `c` specifies, the machine reaches a representation of `x`, at the type `a` |
| `insert_ok` | the condition on the arguments, here as nested pairs; for `insert` it is always `true` |

- **It says** that the Core and the plain function agree on all finite, fully defined arguments, and that the Core terminates there.
- **It does not say** anything about `insert 3 undefined`, or that the functions are right, for example that the tree stays ordered.
- **By itself it is worth little here,** because the plain function is close to a transcription of the Haskell. It is worth more where the two are written differently, or [a property](#a-property) is proved.

## What the theorem means exactly

**The Core** is that of `-O0`. Whether the Core before the optimisations is the same under `-O` has not been checked here. It can differ: according to GHC's user's guide, `-O` turns `assert p e` into `e`.

**The language,** `trusted/Core.antt`, is an untyped lambda calculus with de Bruijn indices, numbered constructors, `let`, `letrec`, `case`, literals, arithmetic and `raise`. Types, coercions, casts and ticks are erased.

**The semantics,** `trusted/Machine.antt`, is a Krivine machine with constructors, `case`, `letrec` and strict primitive operations. `step` is a total function on states, and a state is a thunk with a stack. The machine has not been compared with a published semantics of Core or of lazy evaluation; it is [tested against GHC](#from-the-machine-to-ghc).

- *Call by name.* There is no heap and no update: an argument, a `let` binding or a field is evaluated again at each use.
- *Strictness.* Each `case` evaluates its scrutinee, and `seq` is a `case` with only a default alternative. Strict fields, and arguments and `let`s of an unlifted type, get such a `case`.
- *Exceptions.* There is only one, without content and never caught: `broken`, a state that steps to itself and is not a value. Core that goes wrong, such as a number applied to an argument, reaches it too. Nothing here distinguishes these two from nontermination.
- *Numbers.* `Natural` and `Integer` values are numbers of AnTT. The machine wraps `Int#` at 64 bits, and the definitions of the primitive operations wrap words and narrower integers.

**The relation** `rel`, in `checked/tree/Related.antt`, is between a term of AnTT and a *computation*, a function from a stack to a state. It is defined by recursion on a code for the type:

- *At a data type:* there is one number of steps and one value such that, on every stack, the machine is at this value with that stack after that many steps. The value is the right number, or has the right constructor with fields that are related in turn. So a list is finite. For your own types Prattle prints the relation, and AnTT checks that it is this one for the constructors and fields listed there.
- *At a function type,* for `f` and a computation: if `x` is related to a thunk, then `f x` is related to the computation with that thunk as one more argument. At the last argument `f x` may be *no value*, and then nothing is claimed. Nothing is said about a function that is not applied, so nothing about `seq` on one.
- *At a type variable:* any relation between the terms of an AnTT type and computations that is closed under backward steps. A theorem about a polymorphic function holds for each such relation.

### The condition on the arguments

Of the 238 functions, 18 have a condition that is not always true. Three more have a plain function declared `partial`, and their theorems make a claim only where it gives a value. Excluded arguments are of three kinds:

- *The function throws there.* `lessNatural x y`, which is `x - y`, requires that `y` be at most `x`.
- *It does not terminate there.* `walk` follows a given function over a road of 100 places, and has to finish within 101 rounds, as every terminating walk does.
- *It has a value there.* `part x i` is ``x `shiftR` (8 * i)``, and requires that `i` be at least 0 and below 10^12. A comment there says that the upper bound "is lower than necessary".

A test, `ok`, looks for the third kind on randomly generated calls. It finds some for seven of the 18; `tests/outside.tsv` gives the reasons. Outside of a condition nothing is claimed, not even that a run throws. `checked/prove.sh` prints each condition.

## What no theorem here says

- **Anything about GHC's executable,** time, memory, reading or writing. The theorem on a whole program is about a function from bytes to bytes.
- **Anything about infinite or partly undefined arguments,** except for values at a type variable, such as the elements of `[a]`, and for `firstAbove`, whose list may be infinite. A function passed as an argument has to have a value everywhere, unless the plain function is declared `partial`.
- **That a plain function is right.** It may have the same mistake, above all where a script wrote it. So may an instance, such as `==`, whose AnTT text Prattle generated from its Core; that does not count as a gap.

Two more conditions may be needed. Prattle prints them with each theorem that needs them:

- *If GHC never finds two pointers equal.* Functions of `containers` such as `union` test whether two trees are one object, so sharing can change a result. On the machine the result is always *no*, in GHC not always.
- *If no number below 0 or above 0x10FFFF is made a character.* This is for modules that call `chr#` or a similar function directly.

[LIMITS.md](LIMITS.md#what-no-theorem-here-says-in-detail) has more on each.

## A property

`checked/properties/TreeProps.hs` describes in Haskell what `insert` is for. One of its three properties:

```haskell
p_staysOrdered :: Natural -> Tree -> Say
p_staysOrdered x t = is (rising (keys t)) ==> is (rising (keys (insert x t)))
```

- `keys t` lists the numbers in a tree from left to right, and `rising` checks whether each number in a list is less than the next.
- `Say`, `is` and `==>` come from a small library for claims. A `Say` is a function from a number, the *effort*, to a verdict: `No`, `Unknown` or `Yes`.

QuickCheck tests every property. For this one there is also a theorem about the Core of the same text: for each number, tree and effort, the machine terminates with a verdict that is not `No`. The theorem does not exclude `Unknown`, because some claims, such as "for all values of a type", never give `Yes`. Here `is` and `==>` never give `Unknown`.

## Tests and proofs

In an experiment, `insert` was changed to go left where it should go right. A script generated the plain function from this Core, so both had the mistake, and the theorem held. The property above detected it: QuickCheck refuted the property, and AnTT rejected its proof.

This project takes tests and proofs to be complementary: Prattle helps with both, you choose for each case which to use more, and nobody has measured here which finds more.

- **What a theorem adds:** it covers every finite tree, not only those tried. The difference may not matter: three properties here pass every test and are false only for lists of at least 2^63 elements.
- **What the proofs found** has not been counted. The mistakes found so far in Prattle's trusted files were found by reading, by comparison with GHC, or by writing a part a second time; none by a proof.

### From the machine to GHC

The theorems are about call by name, whereas GHC shares results:

1. *Tested:* a machine with sharing is compared with GHC's compiled code, at `-O0` and `-O1`, on randomly generated calls. The call-by-name machine runs too, but how many of its runs finish in time is not counted.
2. *Proved,* in [`checked/old/need`](checked/old/README.md#need): a machine with sharing reaches a value, or an exception, exactly where the call-by-name machine does, and the values correspond. Such results have been known since [Launchbury's semantics](https://doi.org/10.1145/158511.158618). This machine is written in AnTT, that of the tests in Haskell.

For 2,801 of 3,158 functions and constants in 237 modules, most of them small tests, the values were the same at each call. Of the other 357 most throw on both sides or [were not compared](RESULTS.md#prattle-against-ghc); six differ:

- Two gave a different value, each by one of the [two conditions on GHC](#what-no-theorem-here-says).
- For four the machine throws and GHC does not: two inspect an exception, and two read bytes past the end of a literal.

## What you have to trust

| What | Who or what checks it |
|---|---|
| `trusted/`, about 1,350 lines: the machine, the plugin, the linker, the primitive operations, and the cuts, 70 functions of GHC's library with a handwritten definition | readers, and tests against GHC, for the cuts [at edge values](DEVELOPING.md#does-the-machine-do-what-ghc-does) |
| The words of the statement: `rel`, `of` and `with`; the type and the relation printed for each of your data types; the plain function, or the Haskell text of a property | you |
| The flags for your module: `GHC2024`, `MultiWayIf` and `-O0`, whatever your cabal file says. So write its language, extensions and `-D` flags into the module | you |
| GHC up to and including its simple optimiser, and the definitions of integers in the Rattle repository | taken as they are |
| AnTT, with its built-in arithmetic | its authors, and in part a second kernel |

Of Prattle's scripts you trust the last check, `checked/prove.sh`, and [what it rests on](LIMITS.md#why-the-scripts-are-not-on-the-list). It prints and links the Core again and compares the result with what the others left.

**AnTT is young:** a research preview, not maintained. According to [its overview](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/overview.md#what-a-verdict-rests-on), at the commit that Prattle uses:

- *Against it:* it is three months old, both kernels and the core of the elaborator are days old, one family of AI models wrote and attacked it, and nobody outside has audited it. The main kernel had accepted four proofs of false, since fixed. Eight ways to a false statement are open, known from contrived texts or stale builds. No published theorem shows the rules consistent as a whole. Nothing checks the elaborator where it decides which statement a text means.
- *For it:* the kernel checks every term that the elaborator and the tactics produce. A second kernel checks the proofs again; its rules are, according to the authors, proved consistent, by an unpublished proof. None of the few users has encountered a false statement.

## How far it is

All figures are for GHC 9.14.2; [RESULTS.md](RESULTS.md) says what each counts.

| Theorems about what a function computes | Haskell programs |
|---|---|
| without a gap; in 11 of them some theorem has a condition, or a `partial` plain function | 43 |
| with some plain function that a script generated from the Core, so no spec says what it should do | 10 |
| with a step that is tested and not proved | 1 |
| only under a condition on GHC | 1 |
| only if claims about other functions hold, unproved here | 1 |

Most of the 56 were written for this repository. The largest without a gap are a copy of the machine in Haskell (250 lines) and a loan program (132). In the linker (147) only two small functions are proved.

| Coverage and tests | Result |
|---|---|
| Properties of the example programs that are proved; for the others, often no proof has been attempted | 94 of 313 |
| Top-level functions and constants in 92 of GHC's benchmark programs that Prattle does not refuse, whether or not a proof is easy | 2,546 of 4,943 (52%) |
| Programs of GHC's testsuite whose `main` writes the expected output on the machine, with a [small model of `IO`](ghc-tests/README.md) that no theorem uses | 584 of 1,408 (41%) |

Prattle refuses, among [other things](LIMITS.md#what-prattle-refuses):

- floating-point numbers, arrays, `IO`, mutable variables and calls to C;
- `Text`, `ByteString`, and all packages except `transformers`, `containers` and a part of `base`;
- mutual recursion, constraints such as `Monad m`, GADTs, existential types and type families.

## What it costs

Lines that are empty or only a comment are not counted; [RESULTS.md](RESULTS.md#what-the-proofs-cost) has a fifth case.

| Haskell | Lines | What is proved | Lines of AnTT by hand |
|---|---|---|---|
| `insert` in `Tree.hs` | 6 | it computes its plain function | 9, of which 2 are the plain function |
| the three properties of `Tree.hs` | 25 | none of them gives `No` | 106, besides those about `Tree.hs` |
| a loan program | 132 | the whole program computes its plain function | 466 |
| a program for a water bill | 100 | the same, with one step only tested | 914 |

- **Shared by all:** 3,159 lines about the machine and the relation, and 1,235 about loops of GHC's library.
- **Computing time:** about an hour and a half on two CPUs for all proofs of the Haskell half.

## How a proof is made

**First, by scripts.** A GHC plugin prints the Core as data for AnTT, and a linker collects what your function reaches. An evaluator, a function in AnTT, then runs the Core on unknown arguments, which gives the recursion equation. For `insert`, in mathematical notation, it is:

```
body G x leaf         = gives (node leaf x leaf)
body G x (node l y r) = if x < y then G x l >>= \l' -> gives (node l' y r)
                        else if y < x then G x r >>= \r' -> gives (node l y r')
                        else gives (node l y r)
```

- `G` is the function in its recursive calls, `gives y` a result that is not an exception, and `>>=` propagates exceptions.
- The equation, `insert-is`, holds by `refl`.
- It is proved, once for all programs, that the machine reaches every value that the evaluator gives, so the evaluator need not be trusted.

**Then by hand.** A person or an LLM writes the plain function and proves that it solves the equation; for simple recursion, and for some loops, a script can. For `insert` this is the rest of the *hand file*, `checked/proofs/tree/insert.antt`:

```
insert_size (x1, (x2, _)) = tree_nodes x2

unfolding tree_nodes
insert-solves G (x, (leaf, _)) calls good = insert-is G x leaf
insert-solves G (x, (node l y r, _)) calls good =
    let left_ : G x l ≡ gives (insert x l) = calls (x, (l, tt)) omega refl in
    let right_ : G x r ≡ gives (insert x r) = calls (x, (r, tt)) omega refl in
    insert-is G x (node l y r) ∙ rw (left_, right_) grind_qf
```

`insert_size` decreases with each recursive call, and `calls` is the induction hypothesis for arguments where it is smaller. `good` says that `insert_ok` holds.

## The second half: a proved executable

The theorems above end at Core. A second proof can go from there to machine code, using a formal model of x86 and Linux. It is about the program in [Rattle](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/README.md), whose compiler can prove that an executable satisfies a contract. The contract refers to GHC's Core of the prototype, which has to be total. The verdict is:

*each run of PROGRAM that exits, and whose reads and writes succeed, does what GHC's Core of prototype in LoanProgram.hs evaluates to*

- **Not proved:** that a run terminates and has enough memory.
- **Also trusted:** parts of Rattle's compiler and its models, with [known holes](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/docs/THREAT_MODEL.md#known-holes). Only the main kernel has checked this half.
- **Only what is proved in both halves counts as compiled:** three whole programs and one function in [`rattle/`](rattle/README.md). For a fourth program there, one step of the Haskell half is only tested.

## Other work

- **[hs-to-coq](https://arxiv.org/abs/1711.09286)** translates Haskell into functions of Coq, and the translation is trusted. [With it](https://arxiv.org/abs/1803.06960), 1,202 lines of `containers` were verified, with 8.5 lines of proof per line of code. The authors found no bug. Prattle has proved nothing of that size about `containers`; it trusts a printer and a machine instead of the translation.
- **[Liquid Haskell](https://arxiv.org/abs/1711.03842)** checks claims in the types of a program with an SMT solver. [Eight of its examples](RESULTS.md#eight-that-are-proved) are proved here as theorems about Core, two of them with a premise that the original lacks.
- **[The translator of CakeML](https://doi.org/10.1017/S0956796813000282)** proves theorems of the same form for ML, using an operational semantics. There the program is generated from a function of the logic; here the program comes first.
- **[PureCake](https://doi.org/10.1145/3591259)** is a verified compiler for a lazy language like Haskell. Prattle verifies no part of GHC.

## Try it

You need Linux on x86-64, 13 GB of disk, 9 GiB of memory, a network connection, and a path without spaces. The commands are for Ubuntu 24.04; elsewhere you need the same programs, and Python 3.12 or later.

```sh
sudo apt-get update && sudo apt-get install -y git ca-certificates curl xz-utils cpio python3 build-essential libgmp-dev procps
git clone https://github.com/Mikolaj/Prattle.git prattle && cd prattle
ci/run.sh smoke
```

The last command downloads GHC and the other sources, builds AnTT, makes all proofs, and runs the last check on one of them and a few tests. On two CPUs this takes two hours or more; `ci/run.sh ci` checks everything. If all is well, the last line begins with `== done, exit 0`. The command uses all CPUs, with up to 4 GiB of memory each; `CPUS=0,1 ci/run.sh smoke` uses two. [DEVELOPING.md](DEVELOPING.md#before-you-start) says where it writes, and how to run more tests or use your own GHC.

## Where things are

| Page | What it is for |
|---|---|
| [LIMITS.md](LIMITS.md) | what Prattle refuses, what is trusted, each limit of a theorem |
| [RESULTS.md](RESULTS.md) | what each figure counts |
| [checked/METHOD.md](checked/METHOD.md#a-first-function) | how to prove something about a function, or test a property |
| [rattle/README.md](rattle/README.md) | how to join a proof to a program in Rattle |
| [DEVELOPING.md](DEVELOPING.md), [TESTING.md](TESTING.md) | how to change Prattle, and how its tests work |
| [AnTT's primer](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/primer.md) | the language of AnTT |

In the scripts this repository is called *the kit*; its AnTT modules are named `Deep..`.

## License

Copyright (C) 2026 Mikolaj Konarski

Prattle is under the GNU General Public License, version 3 or, at your option, any later version; the text of version 3 is in [LICENSE](LICENSE). Some parts come from Rattle (Apache License 2.0), GHC (BSD) and the examples of Liquid Haskell (MIT and BSD). [THIRD-PARTY.md](THIRD-PARTY.md) lists them, and `LICENSES/` has the texts. Four of the example programs come from nofib, which states no license, so they are not in this repository: `make.sh` copies them from the downloaded nofib.
