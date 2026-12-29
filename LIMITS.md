# What Prattle accepts, and where its theorems end

The [README](README.md) says what a theorem of Prattle means and what it rests on. This page has the details:

- [What Prattle accepts](#what-prattle-accepts) and [what it refuses](#what-prattle-refuses): whether a theorem about your function is possible.
- [What you have to trust, in detail](#what-you-have-to-trust-in-detail): each file and tool on which a theorem rests.
- [What no theorem here says, in detail](#what-no-theorem-here-says-in-detail): the limits of a theorem that is proved.
- [What the tests would not notice](#what-the-tests-would-not-notice): the mistakes in Prattle that could stay hidden.

## What Prattle accepts

- **Functions** that are recursive, have local loops, or take functions as arguments.
- **Numbers and characters:** `Natural`, `Integer`, `Int`, `Int64`, `Word`, `Word8` to `Word64`, `Char` and strings.
- **Data types:** `Bool`, lists, `Maybe` and pairs; your own data types, also recursive and mutually recursive ones.
- **Classes** such as `Eq`, `Ord` and `Num`.
- **Programs of several modules.**
- **Common loops of GHC's library,** `map` and `++` among them, but not `sort` and `sortOn`: their *hand files*, the AnTT that a person or an LLM writes for a function, are already in `checked/library/`.
- **A function that throws for some arguments.** Its hand file then has a condition, `NAME_ok`, that excludes these arguments, and [sometimes others](#anything-where-the-condition-does-not-hold).

## What Prattle refuses

Usually `checked/start.sh` reports a refusal, in a line with `REFUSED` or `refused` that gives the reason. If what it refuses is in the library, the end of the line, after `called by`, names the functions through which yours reaches it.

**Modules:**

- Every package except `transformers`, `containers` and the part of `base` that GHC keeps in its package `ghc-internal`. So there is no `Text` or `ByteString`.
- A module of the program with the same name as one in these packages, such as `Control.Monad.Trans.State`.
- A name that another module defines twice, such as a field name that two records share.
- A module of the program with a `RULES` pragma, since GHC may then run different code from what is printed.

**Operations:**

- Floating-point numbers, arrays, `IO`, mutable variables, and calls to C.
- Bit operations, such as `.&.`, on `Integer` and `Natural`.
- A literal pattern for a negative `Int`.

**Types:**

- `Int8`, `Int16` and `Int32` in the signature of a function.
- GADTs, but not the syntax of one for an ordinary data type, as in `checked/programs/ListISort_perm.hs`.
- Existential types and type families.
- A data type without constructors, or with a type parameter that occurs in none of its fields.
- A data type `T` that is recursive in one of these ways:
  - inside a function;
  - at other type arguments;
  - as an argument of a data type other than lists, `Maybe` and pairs, as in `Either Int T`.
- A newtype in an argument of itself, as in `Down (Down Int)`.
- A data type of yours with a name that Prattle already uses for a type, such as `List` or `Maybe`.
- A constraint on a type constructor, such as `Monad m`.

**Functions:**

- Mutually recursive functions or local loops.
- A function that passes itself to another one, as in `total (Rose n ts) = n + sum (map total ts)`, unless there is a hand file for this use of the other one, such as `checked/proofs/eval/map.antt`. Only `checked/put.sh` stops at this, with a `TypeMismatch` in a name that ends with `-same`.
- `read` and `readMaybe`, since the parser that they use is a type that contains itself inside a function. For a number, write a `foldl'` over its digits, as in `checked/programs/Lefts.hs`.
- A loop of GHC's library that has no hand file, if the script cannot write one, until one is written by hand.

## What you have to trust, in detail

### The files in `trusted/`

They have about 1,350 lines, about 300 of them in the first three files of the table, and define what the Core of a program means.

| File | What it decides |
|---|---|
| `Core.antt`, `Machine.antt`, `Int64.antt` | the language of the machine, the machine, and arithmetic with 64 bits |
| `PrintCore.hs`, `PrintNames.hs`, `print.sh` | the plugin: how each form of GHC's Core is written in the language of the machine; under which name each module is printed, since GHC has moved some; and with which flags the modules of GHC's library are printed |
| `Link.hs`, `LinkFiles.hs`, `link.sh`, `moved.modules` | the linker: which definition a name refers to, and what makes it stop |
| `Primitives.hs`, `primitives.rows` | what the operations on numbers and addresses that are built into GHC do, and at which width words and narrow integers wrap around; the machine wraps only `Int#`, at 64 bits |
| `cuts.core` | the *cuts*: functions of GHC's library whose definition is replaced by a handwritten one, such as the arithmetic of `Integer`, and `<` on `Natural` in the example of the README |

The linker also uses a list of the functions that are built into GHC, which `checked/PrintFields.hs` gets from GHC.

### The words of the statement

For each theorem:

1. **`rel`, `of` and `with`** are defined in `checked/tree/Related.antt` and `checked/tree/Rules.antt`.
2. **The names of the types,** such as `nat` for `Natural` and `box int` for `Int`, are chosen by `checked/codes.py`: check that they are those of your function. The same program determines whether a theorem holds only under a condition on GHC.
3. **Your data types** are in a file that Prattle prints, `Own.antt`, so look at it once.
   - *The type in AnTT,* and for each constructor its number in Haskell, counted from 0 in the order of the declaration. For example, `node` has `built 1` beside it, and `Node` is the second constructor of `Tree`.
   - *The relation* between a value of this type and a run of the machine, which is what `rel` means at the type. AnTT checks in `own_laws`, by `Law` of `Related.antt`, that it is the relation of the README for the fields and the constructors that `Own.antt` lists: the machine reaches the constructor with that number, and its fields are related in turn.
   - Only a reader can check that a constructor has the right number and the right fields. Prattle takes both from GHC.

For a whole prototype the statement is in `checked/tree/Final.antt`, under the heading *what an observer sees of a value*.

For a property, read:

1. its Haskell text and the helpers in its file;
2. the words for claims, in `checked/properties/Say.hs` and in `Said.hs` beside it. The tests use another `Said.hs`, from `checked/properties/harness/`: it records notes, and skips what `tested` marks as too slow, so there the theorem says more than the test;
3. its theorem in the printed file `Stated.antt`;
4. where the property is about any instance of `Ord`, the laws in `checked/properties/tree/Laws.antt`, since the theorem may have the premise `OrdLaws`: that the instance obeys them.

### The flags for your module

- `checked/core.sh` compiles it with `GHC2024`, `MultiWayIf` and `-O0`, whatever your cabal file says. So the theorem is about the Core that these flags produce.
- Whether the Core before the optimisations is the same under `-O` has not been checked here. It can differ: according to GHC's user's guide, `-O` turns on `-fignore-asserts`, which turns `assert p e` into `e`, and defines a CPP macro.
- A `LANGUAGE` or `OPTIONS_GHC` pragma in the module takes precedence over these flags, even for `-O`.
- GHC uses the `transformers` and the `containers` that come with it. If your build uses another version of one of them, the theorem is not about that version.

### The tools

- **GHC** up to and including its simple optimiser.
- **The definitions of integers** in the Rattle repository.
- **AnTT** with its built-in arithmetic. The authors of Rattle and AnTT call them a research preview, which is not maintained, and say that they have known holes.
  - AnTT is young. According to [its overview](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/overview.md#how-it-has-been-attacked), at the commit that Prattle uses:
    - it is three months old, and both kernels and the core of the elaborator are days old;
    - one family of AI models wrote and attacked it, there are few users, and nobody outside has audited it;
    - the main kernel accepted four closed proofs of false, all fixed since;
    - eight ways to a false statement are open, two of which stand for many similar cases; no user has encountered one;
    - the tactics, such as `omega` and `grind`, are newer still and have been attacked for hours only, not days. The kernels check the terms that the tactics produce.
  - After AnTT has accepted a tree, `antt-core` checks the theorems again. This is AnTT's second kernel, which is slower. Its authors say that they have proved its rules consistent, though not the code around them; they have not published the proof.
  - So you need not trust the fast kernel by itself, but you still have to trust the elaborator, the part of AnTT that turns the text of a statement into what the kernels check. No second program checks that.
  - The holes of AnTT are listed in [its overview](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/docs/overview.md#what-a-verdict-rests-on). False statements were accepted where files of an earlier run were still in use, where AnTT fills in a part of an axiom that a user adds, and where a name or an operator is parsed differently from what the rules say. All but the first are known only from contrived texts. `checked/prove.sh` begins with an empty cache, and rejects a proof that assumes anything.
  - The overview also says that no published theorem covers all rules of AnTT together, so none shows that they are consistent.
  - The holes of Rattle's compiler are in [its threat model](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/docs/THREAT_MODEL.md#known-holes), and concern the programs in `rattle/` only.
  - AnTT's README has [a section on what AnTT trusts](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/antt/README.md#trusted-base).

### Why the scripts are not on the list

The scripts of Prattle may contain mistakes. `checked/prove.sh` guards against that:

- It prints the Core of your program again, links it, and compares the result with what the scripts that make a proof left behind, before and after the kernels run.
- It uses lists of hashes to check whether a tree contains the current handwritten texts. One of these scripts, `put.sh`, wrote the lists.
- `checked/definitions.record` has a hash of each file in `trusted/`, and of each in `checked/tree/` that a statement rests on, in the version that was last read. `prove.sh` stops at a different hash.

But all scripts run with your rights. A script made to deceive you could change what `prove.sh` compares with, keep running in the background, or replace `prove.sh` or AnTT. If you want to trust only the four things above, read `prove.sh` with everything it calls, and the six scripts that write what it checks: `skeleton.py`, `clause.py`, `put.sh`, `codes.py`, `shapes.py` and `said.py`.

## What no theorem here says, in detail

### Anything where the condition does not hold

- The condition of a theorem, `NAME_ok`, mostly excludes the arguments at which the function throws or does not terminate. The theorem does not say that it does so there.
- It can also exclude arguments at which the function has a value. An example is `checked/proofs/bits/part.antt`, whose upper bound is only enough for the proof. AnTT accepts a condition that is too narrow as readily as the right one.
- A step of the tests, `ok`, looks for this on randomly generated calls. `tests/outside.tsv` has what it finds, with the reason: seven of the 18 functions whose condition is not always true, see [RESULTS.md](RESULTS.md#on-which-conditions).
- If the first line of the hand file contains the word `partial` or `rounds`, the plain function gives either a value or `throws`. Where it gives `throws`, the theorem says nothing either.
- `checked/prove.sh TREE` prints each condition.

### What your module means under the flags of your cabal file

GHC stops where the module does not compile without an extension that only your cabal file has. Any other extension, or a `-D` flag for CPP, is silently left out, and the program can then be a different one. `checked/compare.sh`, which compares with GHC, uses the same flags as the proof and does not reveal this. Two examples:

- With `LexicalNegation`, ``-1 `mod` 3`` is 2, and without it -1.
- Under `GHC2021` a local function can have a more general type than under `GHC2024`, so that a `Word8` overflows under only one of the two.

So write the language, the extensions and the `-D` flags of your cabal file into the module.

### How long a program runs, or how much memory it needs

The machine evaluates an argument again at each use, whereas GHC evaluates it once, so the costs differ. For the results there is a proof in [`checked/old/need`](checked/old/README.md#need): a second machine, which evaluates an argument once and keeps it on a heap, reaches a value or an exception exactly where the trusted one does, and the values correspond. That GHC evaluates as this second machine does is not proved. Where a program can detect the sharing, by a comparison of pointers, see [below](#what-ghcs-program-does-with-the-shape-of-a-tree-of-containers).

### Anything about a run of a program

The executable that GHC makes also depends on GHC's other optimisations and its code generator, about which nothing is proved here. The theorem about a whole prototype is about a function from bytes to bytes. How a program reads and writes, and what it does if that fails, is specified by the contract of the Rattle program, as in [`rattle/`](rattle/README.md).

### What GHC's program does with the shape of a tree of `containers`

`insert`, `delete`, `union`, `filter` and others of `Data.Map` and `Data.Set` test whether two trees are one object in memory. Here the result is always *no*, which GHC may always return, but does not always. For a tree that the functions of `containers` have made:

- `insert` and `delete` make the same tree either way;
- `filter`, `union` and `intersection` may make another tree with the same elements.

So the theorem about a function that reaches this test holds *if GHC never finds two pointers equal*. `checked/prove.sh` prints these words and counts the program separately, not among the proved ones.

### What GHC makes of a character above 0x10FFFF

`chr#` and `unsafeChr` make a character from any number, here as in GHC. But GHC treats a comparison with the greatest character as already decided and removes it. The functions of GHC's library check the number first, except for those that decode UTF-8 at an address, such as `unpackCStringUtf8#`.

Where your module calls one of these, `chr#` or `unsafeChr` directly, `checked/prove.sh` prints that the theorem holds *if no number below 0 or above 0x10FFFF is made a character*, and also counts the program separately.

### What happens at an argument that is not finite and fully defined

- **A list has to be finite,** and each of its elements has to have a value. `firsts` in `checked/programs/Lists.hs` is `take`, and its theorem says nothing about `firsts 3 [1 ..]`. The list may be infinite only where the plain function takes an `OpenList`, such as that of `firstAbove` in `checked/programs/Endless.hs`.
- **A function passed as an argument** has to have such a value everywhere, also where it is not called, unless the first line of the hand file contains the word `partial`.
- **A function that makes an infinite list** can have a theorem, such as `take 3 [1 ..]` at `Integer`, but not every use of such a list is supported: `filter`, `zipWith`, `drop`, `dropWhile` and `!!` are not, nor is `zip` with such a list as its first argument. [METHOD.md](checked/METHOD.md#infinite-lists) says which uses are.

`checked/prove.sh` prints this after each theorem, as in *if argument 2 is finite, with a value in each part*.

### That an instance in your module is right

Prattle generates the AnTT text of an instance from its Core, unless you write it. So a wrong `==` is then wrong on both sides. That does not count as a gap in [RESULTS.md](RESULTS.md#what-a-function-computes). The step that joins the hand files prints a line `note:` for each such instance.

### That a function is right, if its plain function was not written by hand

Where there is no hand file, or one with only its first line, Prattle generates the plain function from the Core. A mistake in your function is then in both, and the theorem holds.

- `checked/prove.sh` prints `NO SPEC` for a function of `checked/proofs.list` if this is true of it, or of a function that its plain function calls, and counts the program separately.
- It does not check this for a handwritten theorem, which is in that list after a `#`.
- You can still say what the function should do with a property, see [METHOD.md](checked/METHOD.md#properties).

## What the tests would not notice

- **A mistake in the machine that no comparison shows.** The machine has not been compared with a published semantics of Core or of lazy evaluation. What connects it with GHC is in the README, under [*From the machine to GHC*](README.md#from-the-machine-to-ghc).
- **A cut that is wrong only at values that were not tried.** There are 70 with a handwritten definition. The check `Cuts` compares them with GHC at edge values, with the exceptions named in [DEVELOPING.md](DEVELOPING.md#does-the-machine-do-what-ghc-does). Prattle stops when GHC's text of the function has changed. It does not compare that text with the handwritten definition.
- **What is left out on purpose:**
  - the content of an exception;
  - what is in memory outside of a string literal. GHC's `isUpperCase` and `isLowerCase` read a few bytes past the end of their table, which they do not use. So the first has no value here at the characters 0x1F180 to 0x1F189, and the second has none at 0x1E940 to 0x1E943. `isUpper` and `isLower` have one everywhere.
- **The language of a library module, where it changes no type.** `print.sh` takes it from the cabal file of the library. The check `language` compares only the type of each definition with the one in GHC's build.
- **A plain function that is not what you mean.** The tests detect only that something has changed:
  - For each name in `checked/proofs.list` they state the theorem again. They take it from the type of the Haskell function and the name of the plain function, or from the type that the hand file gives instead, which counts as a condition.
  - A handwritten theorem in that list is compared with `checked/statements.record`.
  - The arguments for which each theorem holds, and what the names in it stand for, except those of the Core, are compared with `checked/definitions.record`. A change of a condition, a plain function or an instance fails until you have read it and run `checked/prove.sh accept TREE`.
  - A change in `trusted/`, or in a file of `checked/tree/` that a statement rests on, fails until you have run `checked/prove.sh accept kit`.
  - No test says whether the function is what you mean, and a theorem in a hand file that no list names can disappear or say less unnoticed.

So read the plain function and the condition of the theorem that you rely on: `checked/prove.sh TREE` prints for which arguments each theorem of a tree holds.
