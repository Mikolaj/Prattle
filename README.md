# Prattle
Prattle is for proving that a fast program in Rattle has the same input and output as a prototype in Haskell, and that the prototype computes the same as a function written in [AnTT](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/README.md), a proof assistant in the style of Agda. Prattle takes the Haskell function in the form that [GHC](https://gitlab.haskell.org/ghc/ghc/-/tree/4639fd4387874d24e236db0ed3ed9e8642455677) gives it after its first steps, in a small language called *Core*.

**What it is for.** A person writes a total prototype in Haskell, an LLM or a person writes a fast program in Rattle, and Prattle is for proving that both have the same input and output. *Total* means that the prototype terminates with a value for every input. [Rattle](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/README.md) is a language like Rust, in which a function can have a contract, and the contracts are written in AnTT. So AnTT connects the two programs: one proof says that the Haskell program computes an AnTT function, and another that the Rattle program computes the same AnTT function. Prattle is for the first of these proofs, and for combining the two.

**Seen as a compiler.** A person or an LLM writes the Rattle program, and with both proofs it can replace the Haskell function. Only functions with both proofs count as compiled, so far no whole program. This is a side effect of the main task: the more Haskell the proofs cover, the more can be compiled. No translator without proofs is planned.

**What works today.** The Haskell half works for small functions. There are theorems about functions of 31 Haskell modules, two of them parts of Prattle. Each theorem says that the Core of a Haskell function, run by a small evaluator, ends with the value of an AnTT function. For 30 modules the proofs have no gap. For one the theorem holds only if six other claims do, and these are not proved. For one module, of 35 lines, the theorem is about a whole program, from the bytes that it gets to the bytes and the exit status that it gives back.

**What does not work today:**
- **The Rattle half.** There is no Rattle program here. The final theorem about the whole program has a premise, which is what a Rattle program would have to ensure.
- **Much of Haskell.** Prattle refuses 60% of the top-level functions in GHC's benchmark programs. It refuses all that use floating-point numbers, `IO`, arrays, or most packages, `containers` among them.
- **Proofs without work.** For each function a person or an LLM writes an AnTT function and a proof, which is often short.
- **Anything about the executable.** A theorem is about Core. It says nothing about the machine code that GHC generates, or about time or memory.

## How it works
1. **Print.** A GHC plugin prints the Core of your module. It does so after the *simple optimiser*, a short pass that GHC runs at every optimisation level, and before all other optimisations. It leaves out the types. The modules of GHC's library are printed in the same way, once.
2. **Link.** A linker collects the definitions that your function reaches. Most of them are printed Core. The operations that are built into GHC, such as `+#`, and some functions of its library have a definition written by hand. The linker stops at a name without a definition, and reports what calls it.
3. **Compute.** The *machine* is an evaluator for Core, about 200 lines of AnTT in `trusted/Machine.antt`. Prattle has a second version of it, which can also run on arguments that are unknown. AnTT runs this second version on the Core of your function. The result is an equation: on the left is one call of the function, on the right is what this call does, with no Core left in it. The right side is called the *clause* of the function. It is proved, once for all programs, that the machine reaches every value that the second version gives, so the second version need not be trusted.
4. **Write.** A person or an LLM writes an ordinary AnTT function, the *plain function*, and a proof that it satisfies the equation. The file with this text is the *hand file*.
5. **Check.** Prattle prints everything else around the hand file, and AnTT checks the result. The folder with all AnTT files for one Haskell module is called a *tree*.

**Tests and proofs** are complementary, and Prattle helps with both; you choose for each case which to use more. A script runs your Haskell function and its plain function on inputs that you write, and compares the results, so a mistake in the plain function can show before the proof. Two things keep test and proof in sync: both use the same plain function, and when you make the tree again after a change of the Haskell function, AnTT refuses a proof that does not fit the new equation.

## An example
`checked/programs/Tree.hs` has a search tree, and a function that puts a number into it:
```haskell
data Tree = Leaf | Node Tree Natural Tree

insert :: Natural -> Tree -> Tree
insert x Leaf = Node Leaf x Leaf
insert x t@(Node l y r)
  | x < y = Node (insert x l) y r
  | y < x = Node l y (insert x r)
  | otherwise = t
```
The hand file is `checked/proofs/tree/insert.antt`. This is everything that was written by hand for `insert`:
```
-- by hand: insert

insert x leaf = node leaf x leaf
insert x (node l y r) = cond (ltb x y) (node (insert x l) y r) (cond (ltb y x) (node l y (insert x r)) (node l y r))

insert_size (x1, (x2, _)) = tree_nodes x2

unfolding tree_nodes
insert-solves G (x, (leaf, _)) calls good = insert-is G x leaf
insert-solves G (x, (node l y r, _)) calls good =
    let left_ : G x l ≡ gives (insert x l) = calls (x, (l, tt)) omega refl in
    let right_ : G x r ≡ gives (insert x r) = calls (x, (r, tt)) omega refl in
    insert-is G x (node l y r) ∙ rw (left_, right_) grind_qf
```
- **The plain function** is `insert`. `cond c a b` is `if c then a else b`, and `ltb` is *less than*.
- **A number that decreases** with each recursive call is `insert_size`, here the number of constructors in the tree. It shows that the recursion terminates.
- **The proof** is `insert-solves`. `insert-is` is the equation from step 3. In it, `G` stands for the function in its recursive calls. `calls` says that these calls are right, which the proof uses for the left and for the right subtree. `gives y` is the result `y`, in contrast to an exception, and `≡` is *equals*. `omega`, `rw` and `grind_qf` are commands with which AnTT finds small proofs.

From this Prattle prints the file `EqInsert.antt`, with this theorem in it. What comes before an arrow is given or assumed, and the last three lines are the conclusion:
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
| `x1 : ℕ`, `x2 : Tree` | any natural number and any tree, as values of AnTT. Prattle printed the AnTT type `Tree` from the Haskell one |
| `x1_thunk`, `x2_thunk` | the same two arguments as the machine has them. A *thunk* is an expression that may still have to be evaluated |
| `of t`, `with c t` | two ways to start the machine: on the thunk `t`; and as `c` says, but with `t` as one more argument |
| `(rel nat).is x c` | started as `c` says, the machine ends, and its result is the number `x` |
| `(rel tree_ty).is x c` | the same for a tree. Subtrees and numbers in the result may still be thunks, and the same holds for each of these |
| ``program z`insert`` | the printed Core of `insert`. The mark `z` stands for your module |
| `delayed ∅ e` | the expression `e` as a thunk, without any variables |
| `insert_ok (..) ≡ true` | a condition on the arguments, whose list ends with `tt`. This hand file states none, so it is printed as one that always holds |

In words: take any two thunks from which the machine gets a number and a tree. Start the machine on the Core of `insert` with these two thunks as arguments. It ends, and its result is the tree that the plain function gives for this number and this tree. The theorem says that both functions are the same. It does not say that they are right, for example that the tree stays in order. That can be proved about the plain function, and then it holds for the Haskell function too.

## How far it is
All figures are from GHC 9.14.2. The test program writes into `tests/9.14.2/` when each test last passed and last failed. In this repository the folder has the results of our runs; on your machine each run writes there the results of its tests.

| What was counted | Result | Where to look |
|---|---|---|
| Haskell modules with theorems | 31, of which 30 without a gap and one with premises | `checked/proofs.list`, `tests/9.14.2/proof.tsv` |
| Checks. Most of them run the machine or a plain function beside GHC on the same inputs | one is expected to fail, `Fields` | `checked/checks.list`, `tests/9.14.2/check.tsv`, and for the reason `tests/expected.tsv` |
| Haskell functions that were turned into AnTT and back into Haskell, with nothing written by hand | 144 of 176 (82%) | `tests/9.14.2/loop.tsv` |
| Top-level functions in 92 programs of nofib, GHC's benchmark programs, that Prattle does not refuse | 1,998 of 4,943 (40%) | `loop/survey.py`, `tests/9.14.2/nofib.tsv` |

- **Without a gap** means that no part of the proof is left open, that both kernels of AnTT accept it and report no assumption, that the theorem has only premises about the arguments, as in the example, and that these can be met: for each theorem AnTT has checked one case, that is, arguments for which all premises hold at once. A theorem without such a case would be true and say nothing. **The module with premises** is `checked/programs/Zlib.hs`, a decoder for the zlib format. The theorem is about its loop `symbols`. It has six more premises: each says that a function which the loop calls computes its plain function. They are not proved here for this program.
- **The check `Fields`** is about a constructor with two strict fields. At `-O0`, GHC 9.14.2 evaluates the last field first, and the machine evaluates the first one first. This matters only where both fields fail, for which of the two failures comes first. No theorem says anything about that.
- **The way back into Haskell** tests the plugin and the machine. Prattle prints the clause of a function as Haskell again, and GHC runs this and the original on up to 1,600 generated arguments, many of them small or equal to others. The figure is the number of functions for which both gave the same result each time. Of the other 32, two throw, or give no value, for some argument where the original has a value; none gave a different value. The remaining 30 did not get that far: for 19 the run of the machine, or the clause, is too long to show, for two AnTT does not accept the clause, for three GHC refuses what was printed, and for six Prattle has no form for a part of the function, such as a pattern for a number below 0.
- **The survey of nofib** determines for each function what would stop Prattle, and proves nothing. That a function is not refused does not mean that its proof is easy, or that AnTT can compute its clause. A few of them do not terminate, so there is no theorem about them: the survey notices this only where the source shows it, for example where each case of a function calls it again, and occasionally it mistakes a function that terminates for one that does not. The survey is of the three suites `imaginary`, `spectral` and `real`; those of nofib for the garbage collector and for parallel programs, and `shootout`, are not in it. Four entries of the three are not among the 92 programs: `real/ben-raytrace` and `real/smallpt` import modules that are not there; `spectral/hartel`, a folder of programs that a translator wrote, and `spectral/secretary`, which nofib's list lacks, are left out by us. In eight of the 92 programs no function is refused, apart from those that do input and output, such as `main`. Most of these eight are small. The largest obstacles, by the first reason that stops a function, are: floating-point numbers; a data type that contains itself at other type arguments, which only two programs have; a loop of GHC's library without a hand file; `IO` and state; mutual recursion.

**What Prattle supports.** Functions that call themselves, with local loops; `Natural`, `Integer`, `Int`, `Int64`, `Word`, `Word8` to `Word64`, `Char` and strings; `Bool`, lists, `Maybe` and pairs; your own data types, also those that contain themselves or each other; functions as arguments; classes such as `Eq`, `Ord` and `Num`; and programs of several modules. For common loops of GHC's library, `map` and `++` among them, the hand files are already in `checked/library/`. A function that throws for some arguments is fine: its hand file then has a condition, such as `insert_ok` above, that excludes these arguments.

**What Prattle refuses,** with a message that says why. Every package but `transformers` and the part of `base` that GHC keeps in its package `ghc-internal`, so there is no `Data.Map`, `Text` or `ByteString`; floating-point numbers, arrays, `IO`, mutable variables, and calls of C; the types `Int8`, `Int16` and `Int32` in the signature of a function; GADTs, existential types, and a data type that contains itself inside a function, inside another of your data types, or at other type arguments; a constraint on a type constructor, such as `Monad m`; a name that another module gives to two things, such as the same field in two records; functions, or local loops, in mutual recursion; a loop of GHC's library without a hand file, until one is written.

## What you have to trust
Claude Opus 5.6, an AI model made by Anthropic, wrote most of the code, the proofs and the texts in this repository, under the direction of Mikolaj Konarski. AnTT checks the proofs. It cannot check that a statement means what you think it means. That rests on four things:
1. **The files in `trusted/`,** about 1,300 lines. They say what the Core of a program means. The table below lists them.
2. **The words of the statement.** `rel`, `of` and `with` are defined in `checked/tree/Related.antt` and `checked/tree/Rules.antt`. For your own data types, Prattle prints a file `Own.antt`. It says which constructor in AnTT stands for which one in Haskell, so check it once. The statement for a whole program is in `checked/tree/Final.antt`, under the heading *what a person reads*.
3. **The flags for your module.** `checked/core.sh` compiles it with `GHC2024`, `MultiWayIf` and `-O0`, whatever your cabal file says. So the theorem is about the Core that comes from these flags. An extension that your module needs beyond them has to be named in the module.
4. **The tools.** These are GHC up to and including its simple optimiser, the definitions of integers in the Rattle repository, and AnTT with its built-in arithmetic. After AnTT has accepted a tree, `antt-core` checks the theorems again. This is AnTT's second kernel, which is slower. Its authors say that they have proved its rules right, though not the code around them; they have not published the proof. So you need not trust the fast kernel by itself, but still the part of AnTT that turns the text of a statement into what the kernels see. AnTT's README has [a section on what AnTT trusts](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/README.md#trusted-base).

| File | What it decides |
|---|---|
| `Core.antt`, `Machine.antt`, `Int64.antt` | the language of the machine, the machine, and arithmetic with 64 bits |
| `PrintCore.hs`, `print.sh` | the plugin: how each form of GHC's Core is written in the language of the machine; and with which flags the modules of GHC's library are printed |
| `Link.hs`, `LinkFiles.hs`, `link.sh`, `moved.modules` | the linker: which definition a name means, and what stops |
| `Primitives.hs`, `primitives.rows` | what GHC's built-in operations on numbers do |
| `cuts.core` | the *cuts*: functions of GHC's library whose definition is replaced by one written by hand, such as the arithmetic of `Integer` |

**What no theorem here says:**
- **How long a program runs, or how much memory it needs.** The machine evaluates an argument again at each use, and GHC evaluates it once: the results are the same, the costs are not.
- **That a Rattle program terminates.** The final theorem is about a run that has ended with an exit status. A program that runs forever, or that dies because stack or memory is used up, is not excluded, just as Rattle's contracts do not exclude it; about its run a second theorem says only that what it has written is the start of the right output.
- **That a function throws, or runs forever.** Where the condition on the arguments does not hold, the theorem says nothing.
- **That an instance in your module is right.** Prattle generates the AnTT version of an instance from its Core, unless you write it. So a wrong `==` is then wrong on both sides. The step that joins the hand files prints a line `note:` for each such instance. The same holds for a function whose hand file has only its first line: its plain function is generated from the Core, and `checked/prove.sh` reports this.

**What the tests would not notice:**
- **A cut that is wrong only at values that were not tried.** Prattle stops when GHC's source of the function has changed. It does not compare that source with the handwritten definition.
- **The least number divided by -1, by an operation that is built into GHC.** `quotInt#`, `remInt#`, `quotRemInt#` and those for 16, 32 and 64 bits, and so `quotInt`, `remInt` and `quotRemInt` of `GHC.Base`, have a value here, but the processor stops GHC's program. The functions `quot`, `rem`, `div` and `mod` check for this case first, so this concerns only a module that calls such an operation by name.
- **What cuts leave out on purpose.** A lookup in GHC's table of Unicode always fails here. So `isAlpha`, `isUpper`, `isLower`, `isAlphaNum`, `isPrint` and `isControl` have no value at any character, and `isSpace` has none above the character 0x377. `isAsciiUpper`, `isAsciiLower` and `isDigit` work. The content of an exception is left out too.
- **Two mistakes in printing.** `print.sh` takes the language of a library module from the cabal file of the library, and nothing compares it with the one that GHC's build used. The plugin refuses a call of C; when we changed it as an experiment, so that it printed an exception instead, no test failed.
- **A plain function that is not what you mean.** For each name in `checked/proofs.list` the tests state the theorem again, from the type of the Haskell function and the name of the plain function, and a handwritten theorem listed there is compared with `checked/statements.record`. They do not notice a change in what such a name stands for, or that any other theorem in a hand file, such as `sums-always` in `checked/proofs/sums/SumsFinal.antt`, has disappeared or become weaker. So read the plain function and the condition of the theorem that you rely on: `checked/prove.sh TREE` prints for which arguments each theorem of a tree holds.

## Try it
You need a machine with Linux on x86-64, 15 GB of free disk and a network connection. AnTT's README says that building AnTT takes 15 minutes and 9 GiB of memory; on GitHub's machine, with 4 CPUs and 16 GB, it took 12 minutes. With at most 4 GiB for each process the build stops. The commands are for Ubuntu 24.04. On another system, install the same programs; Python has to be 3.12 or later. The path of the folder must not have spaces.
```sh
sudo apt-get update && sudo apt-get install -y git ca-certificates curl xz-utils cpio python3 build-essential libgmp-dev procps
git clone https://github.com/Mikolaj/Prattle.git prattle && cd prattle
ci/run.sh smoke
```
The last command downloads GHC 9.14.2 and cabal, the sources of GHC, nofib, Rattle and a Rust compiler, and it builds AnTT and its second kernel, which are parts of the Rattle repository. Then it runs `make.sh`, which prints and links the library and the example programs, and puts all proofs together. The first time this takes about an hour on one CPU, most of it for the proofs, which are distributed over the CPUs; later runs redo only what has changed. Finally it runs a small set of the tests, in about a minute. If all is well, it ends with a line that begins with `== done, exit 0`.

Nearly everything goes into the folder `ci/work`, which you can delete afterwards. Beside it are written only the results of the tests, in `tests/9.14.2/`, and what git ignores, such as four example programs from nofib in `checked/programs/`, and the folder `dist-newstyle/` of cabal. The script uses all CPUs. After AnTT is built, one process runs on each CPU, and each may take up to 4 GiB of memory. To use fewer CPUs, name them: `CPUS=0,1 ci/run.sh smoke`. With `ci` instead of `smoke` the script runs all tests. On GitHub's machine it takes 50 minutes, after AnTT is built. If you have cabal, and GHC 9.14.2 from [ghcup](https://www.haskell.org/ghcup/), the script can use them: run `cabal update`, and then `HC=$(command -v ghc-9.14.2) CABAL=cabal ci/run.sh smoke`.

**To use the scripts by hand,** tell them where everything is. Repeat these lines in each new shell, in the folder `prattle`:
```sh
w=$PWD/ci/work
export GHC_TREE=$w/ghc RATTLE_TREE=$w/tools/rattle ANTT=$w/tools/antt MADE=$w/made CPUS=0,1
export PATH=$w/own/.ghcup/bin:$PATH CABAL_DIR=$w/own/cabal
```
If you gave your own GHC and cabal, leave out the last line, and write `cabal` for `cabal-3.18.2.0` below. Now you can look at the example from above, and test it by itself:
```sh
cat $MADE/trees/tree/antt/src/EqInsert.antt                  # the printed file; the theorem is at its end
cat $MADE/trees/tree/antt/src/Own.antt                       # which constructor stands for which
cabal-3.18.2.0 run prattle-tests -- proof.tree check.insert  # the proofs again, and the plain function beside GHC
```
**A function of your own.** Put it into a file `Mine.hs` with the first line `module Mine (myFunction) where`. A function that is not exported may be missing in GHC's Core. Then:
```sh
checked/start.sh $MADE/trees/mine Mine.hs myFunction  # makes a tree, and lists what needs a hand file and what is refused
mkdir mine; echo '-- by hand: myFunction' > mine/myFunction.antt  # a hand file, with its first line only
checked/put.sh $MADE/trees/mine mine                  # prints EqMyFunction.antt around the hand file, has AnTT check it, and names the holes that are left
```
The file `$MADE/trees/mine/antt/src/EqMyFunction.antt` now has the clause, and a hole `?..` for each part that you have to write. Write these parts into `mine/myFunction.antt`, as in the example above, and run `put.sh` again, until it names no hole. If your function calls itself, there are three holes: the plain function, the number that decreases, and the proof. If it only calls others that have a hand file, as `reverse (map f xs)` does, there may be none, and the first line is enough. For another function of the module that `start.sh` lists, write a hand file too.

As soon as the plain function is written, you can test it, even while the proof is open:
```sh
echo '3 [1, 5, 3]' > calls.txt                        # the arguments of one call on each line, in Haskell; these are for a number and a list
checked/compare.sh $MADE/trees/mine Mine.hs myFunction calls.txt  # runs myFunction in GHC and the plain function in AnTT, and compares
```
[checked/METHOD.md](checked/METHOD.md) continues from here, step by step. It explains how to write a hand file and what a refusal means. The language of AnTT is explained in [its primer](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/primer.md).

## Where things are
In the scripts and their comments, this repository is called *the kit*, and in AnTT the names of its modules begin with `Deep`. To change it, or to use it with another version of GHC, read [DEVELOPING.md](DEVELOPING.md). [TESTING.md](TESTING.md) explains how the tests work.

| Folder or file | What is in it |
|---|---|
| `trusted/` | the text that every theorem rests on |
| `checked/` | the scripts; the example programs in `programs/`; the hand files in `proofs/` and `library/`; in `tree/` the words of the statements and the lemmas |
| `loop/` | the way from Haskell to AnTT and back, and the survey of nofib |
| `partners/` | a comparison of what the contracts in Rattle's library say with functions of GHC that have the same purpose. No Rattle program is run |
| `tests/` | the program that runs all tests, and its results |
| `ci/run.sh` | the script from *Try it*, which GitHub's workflow runs too |
| `make.sh` | makes everything that is printed or compiled, in the folder that `MADE` names, by default `made/` |

## License
Copyright (C) 2026 Mikolaj Konarski

Prattle is under the GNU General Public License, version 3 or, at your option, any later version; the text of version 3 is in [LICENSE](LICENSE). Some parts come from Rattle, under the Apache License 2.0, and from GHC, under its BSD license. [THIRD-PARTY.md](THIRD-PARTY.md) lists them, and `LICENSES/` has the texts, and those of the projects on which Rattle's example for zlib is based. Four of the example programs come from nofib, which states no license, so they are not in this repository: `make.sh` copies them from the downloaded nofib.
