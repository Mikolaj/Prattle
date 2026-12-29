# Prattle
Prattle is for proving that a fast program in Rattle has the same input and output as a prototype in Haskell, and that the prototype computes the same as a function written in [AnTT](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/README.md), a proof assistant in the style of Agda. Prattle takes the Haskell function in the form that [GHC](https://gitlab.haskell.org/ghc/ghc/-/tree/4639fd4387874d24e236db0ed3ed9e8642455677) gives it after its first steps, in a small language called *Core*. It is also for proving that this Haskell function has properties, which are written in Haskell too.

**What it is for.** A person writes a total prototype in Haskell, an LLM or a person writes a fast program in Rattle, and Prattle is for proving that both have the same input and output. *Total* means that the prototype terminates with a value for every input. [Rattle](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/README.md) is a language like Rust, in which a function can have a contract, and the contracts are written in AnTT. So AnTT connects the two programs: one proof says that the Haskell program computes an AnTT function, and another that the Rattle program computes the same AnTT function. Prattle is for the first of these proofs, and for combining the two.

**Seen as a compiler.** A person or an LLM writes the Rattle program, and with both proofs it can replace the Haskell function. Only a function with both proofs counts as compiled, and this repository has five, four whole programs and a function, in [`rattle/`](rattle/README.md): all other proofs are about the Haskell half. This is a side effect of the main task: the more Haskell the proofs cover, the more can be compiled. No translator without proofs is planned.

**What works today.** The Haskell half works for small functions, and for some small programs as a whole. There are two sorts of theorem, both about the Core of a Haskell function, run by a small evaluator:
- **What the function computes.** Its run ends with the value of an AnTT function. There are such theorems about functions of 54 Haskell programs, most of them a single module. Two of these are parts of Prattle: two small functions of its linker, and a copy of its evaluator in Haskell. In 41 programs the proofs have no gap. In nine there is a function without a written specification, so its theorem says only what the Core does; in four of these a script wrote all of the proofs. In one there is a theorem that holds only under a condition on GHC. In one the theorem holds only if six other claims do, and these are not proved. In two, `PayslipProgram.hs` and `WaterBillProgram.hs`, a function that they call is replaced by a second version, since Prattle does not support the first; that both do the same is tested and not proved. For four programs in `checked/programs/` there is a theorem about a whole prototype, a function from the bytes of the input to the bytes of the output and the exit status: `Sums.hs`, a small example; `LoanProgram.hs`, which computes how much pay to withhold for a student loan; `PayslipProgram.hs`, which makes a payslip from hours worked; and `WaterBillProgram.hs`, which divides the water bill of a garden among its plots. Eight programs are examples of Liquid Haskell, with claims that Liquid Haskell proves: that `++` is associative, for example, is here a theorem that GHC's Core of both sides evaluates to the same list.
- **That the function is right in some respect,** for example that no number is lost when one is put into a tree. Such a *property* is written in Haskell, and QuickCheck tests it too. AnTT has proved 94 properties, of functions of 20 programs.

**What does not work today:**
- **The Rattle half, for most programs.** Four whole programs and one function have a version in Rattle that is proved to do what GHC's Core does, in [`rattle/`](rattle/README.md). The proof needs Rattle's compiler, which takes hours to build, so `cabal test` does not run it.
- **Much of Haskell.** Prattle refuses 50% of the top-level functions and constants in GHC's benchmark programs. It refuses all that use floating-point numbers, `IO`, arrays, or most packages.
- **Proofs without work.** For simple recursion, and for some loops, a script writes the AnTT function and its proof, but this AnTT function says what the Core does, and not what it should do. For the rest a person or an LLM writes both. The proof is often short.
- **Anything about the executable.** A theorem is about Core before GHC's optimisations. It says nothing about what these change, about the machine code, or about time or memory.

## How it works
1. **Print.** A GHC plugin prints the Core of your module. It does so after the *simple optimiser*, a short pass that GHC runs at every optimisation level, and before all other optimisations. It leaves out the types. The modules of GHC's library are printed in the same way, once.
2. **Link.** A linker collects the definitions that your function reaches. Most of them are printed Core. The operations that are built into GHC, such as `+#`, and some functions of its library have a definition written by hand. The linker stops at a name without a definition, and reports what calls it.
3. **Compute.** The *machine* is an evaluator for Core, about 200 lines of AnTT in `trusted/Machine.antt`. Prattle has a second version of it, which can also run on arguments that are unknown. AnTT runs this second version on the Core of your function. The result is an equation: on the left is one call of the function, on the right is what this call does, with no Core left in it. The right side is called the *clause* of the function. It is proved, once for all programs, that the machine reaches every value that the second version gives, so the second version need not be trusted.
4. **Write.** A person or an LLM writes an ordinary AnTT function, the *plain function*, and a proof that it satisfies the equation. The file with this text is the *hand file*. Where there is none, a script tries to write one from the clause.
5. **Check.** Prattle prints everything else around the hand file, and AnTT checks the result. The folder with all AnTT files for one Haskell program is called a *tree*.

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
- **The proof** is `insert-solves`. `insert-is` is the equation from step 3. In it, `G` stands for the function in its recursive calls. `calls` says that these calls are right, which the proof uses for the left and for the right subtree, and `good` that the condition on the arguments holds; `insert` has none. `gives y` is the result `y`, in contrast to an exception, and `≡` is *equals*. `omega`, `rw` and `grind_qf` are commands with which AnTT finds small proofs; a table in the guide to AnTT that [checked/METHOD.md](checked/METHOD.md) names shows which one to use when.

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

In words: take any two thunks from which the machine gets a number and a tree. Start the machine on the Core of `insert` with these two thunks as arguments. It ends, and its result is the tree that the plain function gives for this number and this tree. The theorem says that both functions are the same. It does not say that they are right, for example that the tree stays in order. That is what a property is for.

## A property
`checked/properties/TreeProps.hs` says in Haskell what `insert` is for. This is one of its three properties:
```haskell
p_staysOrdered :: Natural -> Tree -> Say
p_staysOrdered x t = is (rising (keys t)) ==> is (rising (keys (insert x t)))
```
`keys` and `rising` are functions of the same file: the numbers of a tree from left to right, and whether each number of a list is less than the next. The words for claims are in `checked/properties/Say.hs`: `is b` claims that `b` is `True`, `==>` is *if .. then*, `/\` is *and*, and `each` claims something of every element of a list. A claim, a `Say`, is a function to a *verdict*, `No`, `Unknown` or `Yes`. Its argument is a number, the *effort*, which matters only for other words of `Say.hs`.

QuickCheck tests every property. For some of them AnTT has a proof too, about the same Haskell text. Then Prattle prints this theorem into the file `Stated.antt`, there without the line breaks in its conclusion:
```
pub p_staysOrdered-stated :
    (x1 : ℕ) (x1_thunk : Thunk Name) → (rel nat).is x1 (of x1_thunk) →
    (x2 : Tree) (x2_thunk : Thunk Name) → (rel tree_ty).is x2 (of x2_thunk) →
    (x3 : ℕ) (x3_thunk : Thunk Name) → (rel nat).is x3 (of x3_thunk) →
    (v : Verdict)
      × (rel verdict_ty).is v (with (with (with (of (delayed ∅ (program z`p_staysOrdered))) x1_thunk) x2_thunk) x3_thunk)
      × ¬ (v ≡ no_)
```
In words: take a number, a tree and an effort, `x3`, as thunks. Start the machine on the Core of the property with them as arguments. It ends with a verdict `v`, and `v` is not `No`, for which AnTT has `no_`. It is not `Unknown` either, though the theorem does not say so: every property that is proved here is built only from `is`, `==>`, `/\` and `each`, and such a property gives only `No` or `Yes`.

## How far it is
All figures are from GHC 9.14.2. The test program writes into `tests/9.14.2/` when each test last passed and last failed. In this repository the folder has the results of our runs; on your machine each run writes there the results of its tests. The results for GHC 9.12.5, with the same hand files, are in `tests/9.12.5/`. They come from GitHub's job for the previous version, and from our runs for all proofs and for the tests added since. Each test that has a result in both folders passes in both or fails in both, except four functions of nofib and one of `checked/tests/Traps.hs`, which Prattle refuses only with GHC 9.14.2. One test, `make.kit`, passes there under a condition that it does not have with GHC 9.14.2: Prattle uses handwritten definitions instead of five functions of GHC that make exceptions, and the functions that GHC's definitions of these five call have not been read in GHC 9.12.5.

| What was counted | Result | Where to look |
|---|---|---|
| Haskell programs with theorems about what a function computes | 54, of which 41 without a gap, nine that have a function without a written specification, one under a condition on GHC, one with premises, and two with a step that is only tested | `checked/proofs.list`, `tests/9.14.2/proof.tsv` |
| Properties of the example programs that AnTT has proved | 94 of 298 (32%), in 20 of 48 modules of properties; three of them only for an order that obeys the laws of `Ord` | `checked/properties/`, `tests/9.14.2/proof.tsv` |
| Checks. Most of them run the machine or a plain function beside GHC on the same inputs | one is expected to fail, `reached` | `checked/checks.list`, `tests/9.14.2/check.tsv`, and for the reason `tests/expected.tsv` |
| Functions and constants of 230 Haskell modules, most of them small tests or parts of Prattle, at which the machine was compared with GHC on calls that a script draws | 2,733 of 3,049 (90%) gave GHC's value each time. Of the others only two have a different value; they are included to show a condition on GHC. Each has a recorded reason, for example that both sides throw at every call | `tests/9.14.2/run.tsv`, `tests/expected.tsv` |
| Worked examples from the pages of GHC's library, of 79 modules, which the machine computes | 709 of 1,148 (62%) gave GHC's value, and none another one; two thirds of the others need a module that Prattle does not print | `checked/manual/`, `tests/9.14.2/run.tsv` |
| Haskell functions that were turned into AnTT and back into Haskell, with nothing written by hand | 190 of 221 (86%) | `tests/9.14.2/loop.tsv` |
| Top-level functions and constants in 92 programs of nofib, GHC's benchmark programs, that Prattle does not refuse | 2,463 of 4,943 (50%) | `loop/survey.py`, `tests/9.14.2/nofib.tsv` |
| Programs of GHC's testsuite whose `main`, run on the machine, writes the output that GHC's file has | 584 of 1,408 (41%). Most of the others reach something that has no meaning here, such as a mutable variable or an array; none shows a value that GHC excludes | `ghc-tests/`, `tests/9.14.2/ghc-tests.tsv` |
| Examples of [Liquid Haskell](https://github.com/ucsd-progsys/liquidhaskell) and of papers about it; a script turns each of them into a property in the form that Prattle uses | Of 3,134 that Liquid Haskell accepts, QuickCheck passes the property of 1,945 (62%); for 319 of these only with small numbers or values, since with larger ones the tests took too long or seldom met the premise. Of 446 that it refuses, a test refutes 250 (56%). Each of the others has a recorded reason, most often that the script has no rule for its form. On small arguments the machine gave GHC's value for 1,784, but for 26 of these no function of the program is in the code that was run | `liquid/`, `tests/9.14.2/liquid-property.tsv`, `tests/9.14.2/liquid-program.tsv` |

- **Without a gap** means that no part of the proof is left open, that both kernels of AnTT accept it and report no assumption, that the plain function was written and not generated by a script (an instance that Prattle generated from the Core does not count here; `checked/prove.sh` names it on a separate line), that no condition on GHC is left, that no step is only tested, that the theorem has only premises about the arguments, as in the example, and that these can be met: for each theorem AnTT has checked one case, that is, arguments for which all premises hold at once. A theorem without such a case would be true and say nothing. The theorem about a whole prototype assumes only that the input consists of bytes, and treats it as a fully evaluated list. **The program with premises** is `checked/programs/Zlib.hs`, a decoder for the zlib format. The theorem is about its loop `symbols`. It has six more premises: each says that a function which the loop calls computes its plain function. They are not proved here for this program.
- **A property without a proof** has the reason in a line above it, often that a proof has not been tried. Three of them are false: they are about the `length` of a list and fail from 2^63 elements on, which no test can show.
- **Eight examples of Liquid Haskell are proved,** beside those of the last row, which are only tested. They are in `checked/programs/`, extracted from the originals. The claims: `++` of lists is associative, and so is `>>=`; two laws of `foldr`; the code of a small compiler leaves the value of its expression on the stack; what a list is after padding on the left; the Ackermann function increases in its second argument; the function that joins two red-black trees of the same black height returns a tree of that height, whether or not it has a red node below a red one; and the evidence that an insertion sort returns shows that its result is a permutation. Two of these claims, on the compiler and on the trees, are proved as properties, and all except the one on the trees by a handwritten theorem. For a law with two sides this theorem says that GHC's Core of both evaluates to the same value, and for the Ackermann function that one value is less than the other; the sides are functions of a module `..Sides.hs`. Two of the theorems have a premise that the original lacks, since numbers wrap around in GHC, but not in the logic of Liquid Haskell.
- **The check `Fields`** is about a constructor with two strict fields. At `-O0`, GHC 9.14.2 evaluates the last field first, and the machine evaluates the first one first, as GHC 9.12.5 does. This matters only where both fields fail, for which of the two failures comes first. No theorem says anything about that. The check allows this one difference and no other.
- **The way back into Haskell** tests the plugin and the machine. Prattle prints the clause of a function as Haskell again, and GHC runs this and the original on up to 3,000 generated arguments, many of them small or equal to others. The figure is the number of functions for which both gave the same result each time. Of the other 31, eight throw, or give no value, for some argument where the original has a value; none gave a different value. The remaining 23 did not get that far: for 12 the run of the machine, or the clause, is too long to show, for four AnTT does not accept the clause, for six GHC refuses what was printed, and one has a pattern for a number below 0, for which Prattle has no form.
- **The survey of nofib** determines for each function what would stop Prattle, and proves nothing. That a function is not refused does not mean that its proof is easy, or that AnTT can compute its clause. A few of them do not terminate, so there is no theorem about them: the survey notices this only where the source shows it, for example where each case of a function calls it again, and occasionally it mistakes a function that terminates for one that does not. The survey is of the three suites `imaginary`, `spectral` and `real`; those of nofib for the garbage collector and for parallel programs, and `shootout`, are not in it. Four entries of the three are not among the 92 programs: `real/ben-raytrace` and `real/smallpt` import modules that are not there; `spectral/hartel`, a folder of programs that a translator wrote, and `spectral/secretary`, which nofib's list lacks, are left out by us. In eleven of the 92 programs no function is refused, apart from those that do input and output, such as `main`. Most of these are small. The largest obstacles, by the first reason that the table has for a function, are: floating-point numbers; a data type that contains itself at other type arguments, which only two programs have; mutual recursion; `IO` and state; a function that does not terminate; a loop of GHC's library without a hand file.

**What Prattle supports.** Functions that call themselves, with local loops; `Natural`, `Integer`, `Int`, `Int64`, `Word`, `Word8` to `Word64`, `Char` and strings; `Bool`, lists, `Maybe` and pairs; your own data types, also those that contain themselves or each other; functions as arguments; classes such as `Eq`, `Ord` and `Num`; and programs of several modules. For common loops of GHC's library, `map` and `++` among them, but not `sort` and `sortOn`, the hand files are already in `checked/library/`. A function that throws for some arguments is fine: its hand file then has a condition, `NAME_ok`, that excludes these arguments, and sometimes others for which the proof would be harder.

**What Prattle refuses.** In most cases `checked/start.sh` reports this, in a line with `REFUSED` or `refused`, and gives the reason. If the cause is in the library, the end of the line lists, after `called by`, the functions through which yours reaches it:
- **Modules.** Every package but `transformers`, `containers` and the part of `base` that GHC keeps in its package `ghc-internal`, so there is no `Text` or `ByteString`; a module of the program with the name of one in these packages, such as `Control.Monad.Trans.State`; a name that another module gives to two things, such as the same field in two records; a module of the program with a pragma `RULES`, since GHC may then run different code from what is printed.
- **Operations.** Floating-point numbers, arrays, `IO`, mutable variables, and calls of C; the operations on bits, such as `.&.`, of `Integer` and `Natural`; a pattern for an `Int` below 0.
- **Types.** `Int8`, `Int16` and `Int32` in the signature of a function; GADTs, except GADT syntax for an ordinary data type, as in `checked/programs/ListISort_perm.hs`; existential types and type families; a data type without constructors, or with a type parameter that is in none of its fields; a data type `T` that contains itself inside a function, at other type arguments, or as an argument of another data type than lists, `Maybe` and pairs, as in `Either Int T`; a newtype in an argument of itself, as in `Down (Down Int)`; a data type of yours with the same name as one that Prattle has a word for, such as `List` or `Maybe`; a constraint on a type constructor, such as `Monad m`.
- **Functions.** Functions, or local loops, in mutual recursion; a function that passes itself to another one, as in `total (Rose n ts) = n + sum (map total ts)`, unless there is a hand file for this use of the other one, such as `checked/proofs/eval/map.antt` (only `checked/put.sh` stops at this, with a `TypeMismatch` in a name that ends with `-same`); `read` and `readMaybe`, since the parser that they use is a type that contains itself inside a function: for a number, write a `foldl'` over its digits, as in `checked/programs/Lefts.hs`; a loop of GHC's library without a hand file, if the script cannot write one, until one is written by hand.

## What you have to trust
Claude Opus 5.6, an AI model made by Anthropic, wrote most of the code, the proofs and the texts in this repository, under the direction of Mikolaj Konarski. AnTT checks the proofs. It cannot check that a statement means what you think it means. That rests on four things:
1. **The files in `trusted/`,** about 1,350 lines. They say what the Core of a program means. The table below lists them. The linker also uses a list of the functions that are built into GHC, which `checked/PrintFields.hs` takes from GHC.
2. **The words of the statement.** `rel`, `of` and `with` are defined in `checked/tree/Related.antt` and `checked/tree/Rules.antt`. The words for the types, such as `nat` for `Natural` and `box int` for `Int`, are chosen by `checked/codes.py`: check that they match the types of your function. The same program determines whether a theorem holds only under a condition on GHC, see below. For your own data types, Prattle prints a file `Own.antt`. It has the type in AnTT, and gives for each constructor the number that it has in Haskell, counted from 0 in the order of the declaration. So check it once: `built 1` is next to `node`, and `Node` is the second constructor of `Tree`. The statement for a whole prototype is in `checked/tree/Final.antt`, under the heading *what a person reads*. For a property, read its Haskell text and the helpers in its file; the words for claims, in `checked/properties/Say.hs` and in `Said.hs` beside it; and its theorem in the printed file `Stated.antt`. Where a property is about any instance of `Ord`, the theorem may have the premise `OrdLaws`. It says that the instance obeys the laws in `checked/properties/tree/Laws.antt`, so read them too.
3. **The flags for your module.** `checked/core.sh` compiles it with `GHC2024`, `MultiWayIf` and `-O0`, whatever your cabal file says. So the theorem is about the Core that comes from these flags. A line `LANGUAGE` or `OPTIONS_GHC` in the module overrides them, even with a `-O`. GHC uses the `transformers` and the `containers` that come with it: if your build uses another version of one of them, the theorem is not about that version.
4. **The tools.** These are GHC up to and including its simple optimiser, the definitions of integers in the Rattle repository, and AnTT with its built-in arithmetic. Rattle and AnTT are described by their authors as a research preview, which is not maintained. After AnTT has accepted a tree, `antt-core` checks the theorems again. This is AnTT's second kernel, which is slower. Its authors say that they have proved its rules right, though not the code around them; they have not published the proof. So you need not trust the fast kernel by itself, but still the part of AnTT that turns the text of a statement into what the kernels see. AnTT's README has [a section on what AnTT trusts](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/README.md#trusted-base).

The scripts of Prattle are not among the four, though they may be wrong. `checked/prove.sh` prints the Core of your program again, links it, and compares the result with what the scripts that make a proof left behind, before and after the kernels run. It checks with lists of hashes, which one of these scripts, `put.sh`, wrote, whether a tree was made from the current handwritten files. `checked/definitions.record` has a hash of each file in `trusted/`, and of each file in `checked/tree/` that a statement rests on, as it was last read, and `prove.sh` stops if a hash is different. But all scripts run with your rights, so a script written to deceive you could change what `prove.sh` compares with, keep running after it should have finished, or replace `prove.sh` or AnTT. If you want to rely only on the four things, read `prove.sh` and what it calls, and the six scripts that write what it checks: `skeleton.py`, `clause.py`, `put.sh`, `codes.py`, `shapes.py` and `said.py`.

| File | What it decides |
|---|---|
| `Core.antt`, `Machine.antt`, `Int64.antt` | the language of the machine, the machine, and arithmetic with 64 bits |
| `PrintCore.hs`, `PrintNames.hs`, `print.sh` | the plugin: how each form of GHC's Core is written in the language of the machine, and under which name a module, since GHC has moved some; and with which flags the modules of GHC's library are printed |
| `Link.hs`, `LinkFiles.hs`, `link.sh`, `moved.modules` | the linker: which definition a name means, and what stops |
| `Primitives.hs`, `primitives.rows` | what GHC's built-in operations on numbers and addresses do |
| `cuts.core` | the *cuts*: functions of GHC's library whose definition is replaced by one written by hand, such as the arithmetic of `Integer` |

**What no theorem here says:**
- **What your module means under the flags of your cabal file.** If the module does not compile without an extension that only your cabal file has, GHC stops. Any other extension, or a `-D` for CPP, is silently left out, and the program can then be a different one. `checked/compare.sh`, which compares with GHC, uses the same flags as the proof and does not show this. With `LexicalNegation`, for example, ``-1 `mod` 3`` is 2, and without it -1. The language matters too: under `GHC2021` a local function can have a more general type than under `GHC2024`, so that a `Word8` overflows under one of the two only. So write the language, the extensions and the `-D` of your cabal file into the module.
- **How long a program runs, or how much memory it needs.** The machine evaluates an argument again at each use, and GHC evaluates it once. The costs differ. The results do not, which is well known but not proved here.
- **Anything about a run of a program.** The theorem about a whole prototype is about a function from bytes to bytes. How a program reads and writes, and what it does if that fails, is a matter for the contract of the Rattle program, as in [`rattle/`](rattle/README.md).
- **What GHC's program does with the shape of a tree of `containers`.** `insert`, `delete`, `union`, `filter` and others of `Data.Map` and `Data.Set` check whether two trees are the same object in memory. Here the answer is always *no*. GHC may always give this answer too, but it does not always do so. For a tree that the functions of `containers` have made, `insert` and `delete` make the same tree either way; `filter`, `union` and `intersection` may make another tree with the same elements. So the theorem about a function that reaches this check holds *if GHC never finds two pointers equal*: `checked/prove.sh` prints these words and counts the program separately, not among the proved ones.
- **What GHC makes of a character above 0x10FFFF.** `chr#` and `unsafeChr` turn any number into a character, here as in GHC. But GHC treats a comparison with the greatest character as already decided and removes it. The functions of GHC's library check the number first, except those that decode UTF-8 at an address, such as `unpackCStringUtf8#`. If your module itself calls one of these, or one of the first two, `checked/prove.sh` reports that the theorem holds *if no number below 0 or above 0x10FFFF is made a character*, and counts the program separately too.
- **That a function throws, or runs forever.** Where the condition on the arguments does not hold, the theorem says nothing. If the first line of the hand file has the word `partial` or `rounds`, the plain function gives either a value or `throws`, and where it gives `throws` the theorem says nothing either.
- **What happens for an argument that is not a complete, finite value.** A list has to be finite, and each of its elements has to have a value: `firsts` in `checked/programs/Lists.hs` is `take`, and its theorem says nothing about `firsts 3 [1 ..]`. A function passed as an argument has to have such a value everywhere, even where it is not called, unless the hand file has the word `partial` in its first line. `checked/prove.sh` prints this after each theorem, as in *if argument 2 is finite, with a value in each part*. An infinite list has no plain function either, so there is no theorem about a function that makes one, even if it uses only the beginning, as `take 3 [1 ..]` does at `Integer`. This also applies to `replicate`, which GHC defines with `repeat`.
- **That an instance in your module is right.** Prattle generates the AnTT version of an instance from its Core, unless you write it. So a wrong `==` is then wrong on both sides. The step that joins the hand files prints a line `note:` for each such instance.
- **That a function is right, if nobody wrote its plain function.** Where there is no hand file, or one with only its first line, Prattle generates the plain function from the Core. A mistake in your function is then in both, and the theorem holds. `checked/prove.sh` prints `NO SPEC` for a function of `checked/proofs.list` if this applies to it, or to a function that its plain function calls, and counts the program separately. It does not check this for a handwritten theorem, which is listed there after a `#`. You can still state what the function should do as a property, see `checked/METHOD.md`.

**What the tests would not notice:**
- **A cut that is wrong only at values that were not tried.** Prattle stops when GHC's source of the function has changed. It does not compare that source with the handwritten definition.
- **What is left out on purpose:** the content of an exception, and what is outside a string literal in memory. GHC's `isUpperCase` and `isLowerCase` read a few bytes past the end of their table, which they do not use, so the first has no value here at the characters 0x1F180 to 0x1F189, nor the second at 0x1E940 to 0x1E943. `isUpper` and `isLower` have one everywhere.
- **The language of a library module, where it changes no type.** `print.sh` takes it from the cabal file of the library. The check `language` compares the type of each definition with the one in GHC's own build, and nothing else.
- **A plain function that is not what you mean.** For each name in `checked/proofs.list` the tests state the theorem again, from the type of the Haskell function and the name of the plain function, or from the type that the hand file gives instead, which counts as a condition; and a handwritten theorem listed there is compared with `checked/statements.record`. They also compare with `checked/definitions.record` for which arguments each theorem holds, and what the names in it stand for, except those of the Core: a change of a condition, a plain function or an instance fails until it has been read and `checked/prove.sh accept TREE` has been run. A change in `trusted/`, or in a file of `checked/tree/` that a statement rests on, fails until `checked/prove.sh accept kit` has been run. No test checks whether the function is what you mean, and a theorem in a hand file that no list names can disappear or become weaker unnoticed. So read the plain function and the condition of the theorem that you rely on: `checked/prove.sh TREE` prints for which arguments each theorem of a tree holds.

## Try it
You need a machine with Linux on x86-64, 13 GB of free disk and a network connection. AnTT's README says that building AnTT takes 15 minutes and 9 GiB of memory. With at most 4 GiB for each process the build stops. The commands are for Ubuntu 24.04. On another system, install the same programs; Python has to be 3.12 or later. The path of the folder must not have spaces.
```sh
sudo apt-get update && sudo apt-get install -y git ca-certificates curl xz-utils cpio python3 build-essential libgmp-dev procps
git clone https://github.com/Mikolaj/Prattle.git prattle && cd prattle
ci/run.sh smoke
```
The last command downloads GHC 9.14.2 and cabal, the sources of GHC, nofib, Rattle and a Rust compiler, and it builds AnTT and its second kernel, which are parts of the Rattle repository. Then it runs `make.sh`, which prints and links the library and the example programs, and puts all proofs together. The first time `make.sh` takes about an hour and a half on two CPUs, most of it for the proofs, which are distributed over the CPUs. Later runs skip a step if nothing that it uses has changed, and redo only those proofs for which something has changed. Finally the command runs a small set of the tests, in about a minute. If all is well, it ends with a line that begins with `== done, exit 0`.

Nearly everything goes into the folder `ci/work`, which you can delete afterwards. Beside it are written only the results of the tests, in `tests/9.14.2/`, and what git ignores, such as four example programs from nofib in `checked/programs/`. The script uses all CPUs. After AnTT is built, one process runs on each CPU, and each may take up to 4 GiB of memory. To use fewer CPUs, name them: `CPUS=0,1 ci/run.sh smoke`. With `ci` instead of `smoke` the script runs all tests except the longest ones, which are those over nofib, over most examples of Liquid Haskell, over most examples from the pages of GHC's library, and over GHC's testsuite. After `make.sh` these tests take about five hours on two CPUs of our machine. If you have cabal, and GHC 9.14.2 from [ghcup](https://www.haskell.org/ghcup/), the script can use them: run `cabal update`, and then `HC=$(command -v ghc-9.14.2) CABAL=cabal ci/run.sh smoke`.

**To use the scripts by hand,** tell them where everything is. Repeat these lines in each new shell, in the folder `prattle`; `CPUS` names the CPUs to use, here the first two:
```sh
w=$PWD/ci/work
export GHC_TREE=$w/ghc RATTLE_TREE=$w/tools/rattle ANTT=$w/tools/antt MADE=$w/made CPUS=0,1
export PATH=$w/own/.ghcup/bin:$PATH CABAL_DIR=$w/own/cabal
```
If you gave your own GHC and cabal, leave out the last line, and write `cabal` for `cabal-3.18.2.0` below. Now you can look at the example from above, and test it by itself:
```sh
cat $MADE/trees/tree/antt/src/EqInsert.antt                  # the printed file; the theorem is at its end
cat $MADE/trees/tree/antt/src/Own.antt                       # the data type in AnTT; the number behind `built` is that of the constructor in Haskell
cat $MADE/trees/treeprops/antt/src/Stated.antt               # the theorems about the properties of this program
cabal-3.18.2.0 run prattle-tests -- proof.Tree check.insert  # the proofs again, and the plain function beside GHC
```
**A function of your own.** Put it into a file `Mine.hs` with the first line `module Mine (myFunction) where`. Its imports follow, such as `import Numeric.Natural`. The name of the module must not have a dot. A function that is not exported may be missing in GHC's Core. Then:
```sh
checked/start.sh $MADE/trees/mine Mine.hs myFunction  # makes a tree, and lists what needs a hand file and what is refused; look for REFUSED, since it may end without an error all the same
mkdir mine; echo '-- by hand: myFunction' > mine/myFunction.antt  # a hand file, with its first line only
checked/put.sh $MADE/trees/mine mine                  # prints EqMyFunction.antt around the hand file, has AnTT check it, and names the holes that are left
```
There is a shorter way: if the folder `mine` is empty, `put.sh` runs a script that tries to write the plain function and the proof, and for simple recursion this often works. Such a plain function says what the Core does, and not what the function should do. With the hand file, `$MADE/trees/mine/antt/src/EqMyFunction.antt` now has the clause, and a hole `?..` for each part that you have to write. Write these parts into `mine/myFunction.antt`, as in the example above, or for a list as in `checked/proofs/treeprops/count.antt`, and run `put.sh` again, until nothing follows `EqMyFunction: exit 0, holes: `. It exits without an error even while holes are left. If your function calls itself, there are three holes: the plain function, the number that decreases, and the proof. If it does not, but tests something, there are two, without the number. If `$MADE/trees/mine/out/EqMyFunction.put` says that `throws` is in the clause, check whether a test before it rules that out, as in `if x < y then y - x else x - y`; if not, the function throws for some arguments, and you have to write the condition too, as in `checked/proofs/numbers/lessNatural.antt`. If it only calls others that have a hand file, as `reverse (map f xs)` does, there may be none, and the first line is enough. If the hole `?clause` is left, AnTT did not show the clause, and `$MADE/trees/mine/out/EqMyFunction.put` says why. `start.sh` takes several names, and lists each function that needs a hand file; write one for each. After a change of `Mine.hs` run `start.sh` again, and then `put.sh`, which stops if you forget the first.

As soon as `put.sh` has inserted your plain function, you can test it, even while the proof is open:
```sh
echo '3 [1, 5, 3]' > calls.txt                        # the arguments of one call on each line, as Haskell shows them, so no `[1 .. 5]` and no `1 + 2`; these are for a number and a list
checked/compare.sh $MADE/trees/mine Mine.hs myFunction calls.txt  # runs myFunction in GHC and the plain function in AnTT, and compares
```
When `put.sh` names no hole, AnTT has accepted the proof. The other requirements are checked only for the programs in `checked/proofs.list`: that the second kernel accepts it too, that the premises can be met, that the plain function was written and not generated by a script, and that no condition on GHC is left. [DEVELOPING.md](DEVELOPING.md) explains how to add your program there, under *A new program with a proof*.

[checked/METHOD.md](checked/METHOD.md) continues from here, step by step. It explains how to write a hand file and what a refusal means. The language of AnTT is explained in [its primer](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/primer.md), and in short in [the guide that METHOD.md names](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/skills/antt/SKILL.md).

**The properties** are in `checked/properties/`, a module for most programs: `without.list` there says why the others have none, and `of.sh` which modules are not named after their program. These commands need cabal to have built the test program once. [METHOD.md](checked/METHOD.md#properties) explains how to write a property and prove it. The last command is for people who do not know Haskell: it opens a program with the wish of the customer and these properties, and shows what can be typed; `Loan` and the names in `scenarios/` work too.
```sh
checked/properties.sh Tree        # what the tests say of each property of Tree, and whether it is proved, or why not
checked/properties.sh wrong Tree  # wrong versions of the program, each of which a property has to notice, unless its line gives a reason
checked/play/play.sh WaterBill    # the program, its wish and its properties, to play with
```

## Where things are
In the scripts and their comments, this repository is called *the kit*, and in AnTT the names of its modules begin with `Deep`. To change it, or to use it with another version of GHC, read [DEVELOPING.md](DEVELOPING.md). [TESTING.md](TESTING.md) explains how the tests work.

| Folder or file | What is in it |
|---|---|
| `trusted/` | the text that every theorem rests on |
| `checked/` | the scripts; the example programs in `programs/`; the hand files in `proofs/` and `library/`; in `tree/` the words of the statements and the lemmas; in `properties/` the properties of the programs, and what tests them; in `manual/` the examples from the pages of GHC's library; in `second/` a second printer of Core, for a comparison; in `old/` proofs of earlier designs that are no longer developed |
| `loop/` | the way from Haskell to AnTT and back, and the survey of nofib |
| `partners/` | a comparison of what the contracts in Rattle's library say with functions of GHC that have the same purpose. No Rattle program is run |
| `rattle/` | programs in Rattle whose contract names GHC's Core of a prototype, and the command that has Rattle's compiler prove them |
| `scenarios/` | ten everyday programs, each with the wish of a customer, properties that say it, and wrong versions |
| `liquid/` | the examples of Liquid Haskell as their authors wrote them, and what makes tests of them |
| `ghc-tests/` | what runs programs of GHC's testsuite on the machine, with a small model of `IO` that no theorem uses |
| `tests/` | the program that runs all tests, and its results |
| `ci/run.sh` | the script from *Try it*, which GitHub's workflow runs too |
| `make.sh` | makes everything that is printed or compiled, in the folder that `MADE` names, by default `made/` |

## License
Copyright (C) 2026 Mikolaj Konarski

Prattle is under the GNU General Public License, version 3 or, at your option, any later version; the text of version 3 is in [LICENSE](LICENSE). Some parts come from Rattle, under the Apache License 2.0, and from GHC, under its BSD license. [THIRD-PARTY.md](THIRD-PARTY.md) lists them, and `LICENSES/` has the texts, and those of the projects on which Rattle's example for zlib is based. Four of the example programs come from nofib, which states no license, so they are not in this repository: `make.sh` copies them from the downloaded nofib.
