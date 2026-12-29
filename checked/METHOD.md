# From a Haskell function to a theorem about the machine

This page explains how to get AnTT to accept that GHC's Core of a total Haskell function, on the trusted machine, reaches the value of your plain function.

| You want to | Go to |
|---|---|
| try it once, from a small file to an accepted proof | [A first function](#a-first-function) |
| look a command up | [Commands](#commands) |
| work through a program | [Steps](#steps), [the hand file](#what-you-keep-the-hand-file), [what the tool writes by itself](#what-the-tool-writes-by-itself) |
| understand a message or a word in a clause | [What refusals mean](#what-refusals-mean) |
| prove something about a certain feature | [Loops by turns](#loops-by-turns), [loops without a known bound](#loops-without-a-known-bound), [recursive types](#recursive-and-mutually-recursive-types), [characters](#characters-and-strings), [bits and wide numbers](#operations-on-bits-and-wide-numbers), [type classes](#type-classes), [loops of GHC's library](#loops-of-ghcs-library), [infinite lists](#infinite-lists), [functions as arguments](#functions-as-arguments), [strict fields](#strict-fields) |
| keep a proof, so that the tests run it | [Keep a proof](#keep-a-proof) |
| say what a function is for, test that and prove it | [Properties](#properties) |
| prove a whole program, for Rattle | [A whole prototype](#a-whole-prototype) |

**Before you begin:**

- Run `make.sh` once, as in *Try it* of the [README](../README.md#try-it), and set the variables listed under [To use the scripts by hand](#to-use-the-scripts-by-hand). Everything runs on the CPUs that `checked/on` names.
- Read `skills/antt/SKILL.md` of the Rattle repository, which `ci/run.sh` leaves in `ci/work/tools/rattle`. Its table *Which tactic* says which tactic to use when.
- Three terms: the *hand file* of a function has what a person or an LLM writes for it. The *clause* of a function is the right side of its recursion equation, `NAME-is`. The *tree* of a program is all AnTT files for it.
- Run the commands from the top of this repository.
- Files that are named here without `checked/` in front, such as `programs/Walk.hs`, `proofs/walk/`, `library/append.antt` or `machine/Machine.kinds`, are in `checked/`. `Cases.antt` and similar files are in `checked/tree/`.
- DIR is any folder, preferably below `$MADE/trees/`.

## A first function

### To use the scripts by hand

Tell the scripts where everything is. Repeat these lines in each new shell, in the folder `prattle`; `CPUS` names the CPUs to use, here the first two:

```sh
w=$PWD/ci/work
export GHC_TREE=$w/ghc RATTLE_TREE=$w/tools/rattle ANTT=$w/tools/antt MADE=$w/made CPUS=0,1
export PATH=$w/own/.ghcup/bin:$PATH CABAL_DIR=$w/own/cabal
```

If you supplied your own GHC and cabal, leave out the last line, and write `cabal` for `cabal-3.18.2.0` below. Now you can look at the example of the README, and test it separately:

```sh
cat $MADE/trees/tree/build/Tree.dump-ds                      # GHC's Core
cat $MADE/trees/tree/antt/src/EqInsert.antt                  # the printed file; the theorem is at its end
cat $MADE/trees/tree/antt/src/Own.antt                       # the data type in AnTT; the number behind `built` is that of the constructor in Haskell
cat $MADE/trees/treeprops/antt/src/Stated.antt               # the theorems about the properties of this program
cabal-3.18.2.0 run prattle-tests -- proof.Tree check.insert  # the proofs again, and the plain function beside GHC
```

### From a Haskell file to an accepted proof

**1. Write the Haskell** into a file `Mine.hs`:

- Its first line is `module Mine (myFunction) where`. The name of the module must not contain a dot. A function that is not exported may be missing in GHC's Core.
- Its imports follow, such as `import Numeric.Natural`.

**2. Make the tree** and put into it a hand file that has only its first line:

```sh
checked/start.sh $MADE/trees/mine Mine.hs myFunction  # makes a tree, and lists what needs a hand file and what is refused; look for REFUSED, since it may end without an error all the same
mkdir mine; echo '-- by hand: myFunction' > mine/myFunction.antt  # a hand file, with its first line only
checked/put.sh $MADE/trees/mine mine                  # prints EqMyFunction.antt around the hand file, has AnTT check it, and names the holes that are left
```

`start.sh` takes several names, and lists each function that needs a hand file; write one for each.

There is a shorter way: if the folder `mine` is empty, `put.sh` runs a script that tries to write the plain function and the proof, and for simple recursion it often succeeds. Such a plain function says what the Core does, and no spec says that this is what it should do.

**3. Fill the holes.** With the hand file, `$MADE/trees/mine/antt/src/EqMyFunction.antt` now has the clause, and a hole `?..` for each part that you have to write. How many there are depends on the function:

- If it is recursive, three: for the plain function, the number that decreases, and the proof.
- If it is not recursive but has tests, two: all but the number.
- If it only calls others that have a hand file, as in `reverse (map f xs)`, there may be none, and the first line is enough.

If the hole `?clause` is left, AnTT did not show the clause, and `$MADE/trees/mine/out/EqMyFunction.put` says why.

If that file says that `throws` is in the clause, check whether an earlier test rules this out, as in `if x < y then y - x else x - y`. If not, the function throws for some arguments, and you have to write the condition too, as in `checked/proofs/numbers/lessNatural.antt`.

Write these parts into `mine/myFunction.antt`, as in the example of the README, or for a list as in `checked/proofs/treeprops/count.antt`. Run `put.sh` again, until nothing follows `EqMyFunction: exit 0, holes: `. It exits without an error even while holes are left.

**4. Test the plain function** as soon as `put.sh` has put it in, even while the proof is unfinished:

```sh
echo '3 [1, 5, 3]' > calls.txt                        # the arguments of one call on each line, as Haskell shows them, so no `[1 .. 5]` and no `1 + 2`; these are for a number and a list
checked/compare.sh $MADE/trees/mine Mine.hs myFunction calls.txt  # runs myFunction in GHC and the plain function in AnTT, and compares
```

It cannot compare a function over a `newtype` of your program around data, such as `newtype Age = Age Natural`: GHC shows `Age 5` and the plain function 5, and there `DIFFERENT` does not mean that your plain function is wrong.

**5. After a change of `Mine.hs`** run `start.sh` again, and then `put.sh`, which stops if you forget the first.

**When `put.sh` names no hole,** AnTT has accepted the proof. The other requirements apply only to the programs in `checked/proofs.list`: that the second kernel accepts the proof too, that the premises can be satisfied, that the plain function was written by hand, and that no condition on GHC is left. [DEVELOPING.md](../DEVELOPING.md#a-new-program-with-a-proof) says how to add your program there.

## Commands

```
checked/start.sh DIR FILE.hs NAME...               # Core of the NAMEs and all they call, linked, in an AnTT project DIR/antt; says which functions need a file
python3 checked/skeleton.py DIR NAME [turns]       # writes DIR/antt/src/EqNAME.antt, with holes `?..` where you write, and computes its clauses
python3 checked/clause.py DIR EqNAME [again]       # computes each clause that is still `?clause`, imports missing names, checks; `again`: all clauses anew
checked/check.sh DIR EqNAME                        # checks a file, holes shown; `all`: the whole tree without the cache, holes refused
checked/compare.sh DIR FILE.hs NAME INPUTS         # GHC on the prototype and `antt nf` on the plain function, on the same inputs
checked/take.sh DIR EqNAME FILE 'NAME [turns]'     # writes to FILE what you wrote: the hand file
checked/put.sh DIR HANDS                           # makes every Eq file of DIR from the hand files in the folder HANDS and fresh prints; writes one itself where there is none
checked/put.sh DIR HANDS NAME                      # the same after a change of the hand file of NAME: begins with it, and leaves what was made of the functions before it
python3 checked/writes.py DIR NAME [partial]       # writes the hand file of one function by itself, tries it, and leaves it in DIR/written/
```

- **After a change of FILE.hs, of GHC or of the kit:** run `start.sh`, then `put.sh`. No Eq file is kept.
- **If the Haskell has changed since `start.sh`,** `put.sh` stops, and `check.sh` ends with a line `STALE:` and an error. The same happens for a tree made by an older `start.sh`, which did not yet record where the Haskell is.

| File | Contents |
|---|---|
| `DIR/build/MODULE.dump-ds` | the Core |
| `DIR/order` | the order in which the Eq files are made |
| `DIR/out/EqNAME.print` | the printed file, before your text is in it |
| `DIR/out/EqNAME.put` | all output of `skeleton.py` and `clause.py`, for a function that `put.sh` makes |
| `DIR/out/EqNAME.refused` | a file written by the tool that AnTT refused |
| `DIR/written/` | what the tool wrote |

## Steps

1. **`start.sh`.** It prints the data types with their names in AnTT, and the functions that need a file, callees first.
   - It exits with 0 even if functions are refused: look for `REFUSED` in the list.
   - It reports each function that makes an infinite list, such as `[0 ..]`. Such a function gets the word `endless` automatically, see [Infinite lists](#infinite-lists).
   - The list includes functions that depend on a dictionary and that no clause reaches; a function needs your file only if a clause names it.
2. **`put.sh` with an empty folder,** see [What the tool writes by itself](#what-the-tool-writes-by-itself). For each function that is left, callees first:
   - Write a hand file with only its first line, `-- by hand: NAME`, beside those that are done, and run `put.sh` over the folder. It makes the Eq files of all hand files again. The Eq file then has the clause, and a line on the screen, `EqNAME: exit 0, holes: ..`, names what is left to write.
   - `skeleton.py` prints one function too, but only `put.sh` adds the files of `library/`.
   - A callee that already has an `Eq` file gets an *entry* in the table of the caller: the call to it stays a call in the clause. The Core of any other callee is run, so that its text becomes a part of the clause.
   - If a loop does not recur on a part of an argument, add `turns`.
3. **Read the clause,** the right side of `NAME-is`: what the Core does on unknown arguments; `G` is the function itself.
4. **Write what is listed under WRITE:**
   - *The plain function*, total. Compare it with GHC by `compare.sh` before you prove anything, see below.
   - *`size`*, a number that decreases with each recursive call.
   - *`ok`*, the arguments for which the theorem is to hold; `true` unless the clause has a `throws` that the guards before it do not refute. After you change it, run `clause.py .. again`: the clauses of the callers contain it.
   - *`solves`*, by clauses on the argument that the clause takes apart, `NAME-is G .. ∙ ..`. State each call as a typed `let`: `let call : G .. ≡ gives (f ..) = calls (.., tt) omega grind in .. rw call grind`. For a test whose outcome the proof needs, use `either` of `Cases.antt`. See `proofs/ride/ride.antt`.
   - Whatever `ok` or `size` calls has to be `unfoldable pub`.
5. **Check:** `checked/check.sh DIR all` exits with 0. In `DIR/antt`, `antt report --no-cache src` has the verdict `accepted` and nothing in `"assumed"` under `"trust"`; `"clean": false` only says that native arithmetic is on.
   - The binary is `antt-target/release/antt` in the kit, or `ANTT`. `checked/assumed.py` reads the report.
   - For a tree that `make.sh` has made, `checked/prove.sh TREE` does all this and runs the second kernel too, see [Keep a proof](#keep-a-proof).

**While you write:**

- After you edit the hand file, run `put.sh DIR HANDS NAME`, which begins with this function and continues with those after it, in the order of `DIR/order`. Without NAME it makes the Eq files of all functions again, which takes minutes for a program.
- After you edit the Eq file, run `clause.py DIR EqNAME`: it imports missing names and checks, for this file only. So try things in the Eq file, and let `take.sh` write the hand file.
- Try a lemma in a separate module, which is checked in seconds where a long Eq file takes minutes: `DIR/antt/src/Lemmas.antt`, with the line `pub mod Lemmas` in `Lib.antt` beside it, and `checked/check.sh DIR Lemmas`.
- `grind` does most of the proof if the `unfolding` line has the plain function, `on fine fits fits_with`, and for bounds `fits_int`; with data types also `level level_at fits_all`.

**The inputs of `compare.sh`** are values as Haskell shows them: `[1 .. 5]`, `1 + 2` or `0x10` is refused.

- Neither a `Map` nor a `newtype` of the program around data can be compared in this way, since the two sides show them differently.
- For a type variable the inputs have a `Natural`, with its `Eq`, `Ord` or `Num`.
- An argument that is a function is given as a name that the inputs define for both sides, `haskell half = ..` and `antt half = ..`: `inputs/Handed.times`, `inputs/Steps.all_`.

## What you keep: the hand file

An Eq file is printed text with your text inserted, and it is made again each time. What is kept is `checked/proofs/TREE/NAME.antt`, which has only your text. Examples: `proofs/walk/walk.antt`, `proofs/tree/insert.antt`. There are two ways to get one:

- Write it, and let `put.sh` make the Eq file.
- Print the Eq file with `skeleton.py`, work in it, and let `take.sh` write the hand file. For an Eq file that `put.sh` made, `take.sh` has a printed file to compare it with only if the hand file had nothing but its first line.

EqNAME is `EqMyFunction` for `myFunction`; both scripts print the name.

### The first line

It is `-- by hand: NAME`, then the words that `skeleton.py` was given: `turns`, `rounds`, `partial`, `chars`, `open`, `unbounded`, and for [infinite lists](#infinite-lists) `endless`, `within`, `sized` and `map=0`. Two more remove an unwanted entry, and can be repeated:

- `-in=NAME`: no entry for the callee NAME, whose text is then run. The kit does this automatically for an instance of GHC's library whose method is passed on, as `sum` passes on the `+` of `Integer`.
- `-argN`: no entry for the N-th function that is passed on, as in `proofs/payslipprogram/payslip.antt`.

A file without such a line is a module of yours and is copied unchanged (`proofs/symbols/`).

### The rest

- **`use` lines** come first, only for names that your text needs beyond those in the printed file. Then come paragraphs, with a blank line between them, in the order of the Eq file.
- **What a text can use:** only the files that are made before it. `put.sh` determines the order by the calls in the Core, callees first, and not by your `use` lines.
- **A declaration that the printed file has** is written without its signature: its clauses replace the printed ones. A line `unfolding a b` above them adds names to the printed line. Write a signature only where it differs from the printed one.
- **A new declaration of yours** is written in full. It is placed before the first of the declarations that follow it in your file, or else at the end.
- **A function whose name is a word of AnTT or of the kit,** such as `both` or `ends`, is `both_` in the printed file, so in your file too: `both_ x = ..`, `both_-is`, `both__size`. The first line keeps `both`. `put.sh` prints this.
- **What must not be in it:** a name with a number of GHC, such as `$dEq_28`, or a place in the Core. The printed file has these.

**A loop** is `mod WORD (x : T) .. where`, and its declarations are indented by two. WORD is NAME, `_` and the name that the loop has in the Haskell; `x` stands for the variables that are free in it.

- If the loop or `x` is later renamed in the Haskell, the names in your file stay: the printed file adopts them, and `put.sh` prints a `note:`. They are matched by the types of the free variables, and by their order where several fit.
- A `mod _ (..) where` that you put around some lemmas silently loses this line: give each lemma its arguments instead.

**A function that is passed on** gets a name of your choice, and is identified by its plain function: `mod added_plus where` with `added_plus x1 x2 = x1 +ℤ x2`, exactly as the clause has it.

- What is free in it goes into the `mod` line, as for a loop: `mod added_plus (step : ℕ) where`. Here too your names stay if the Haskell is renamed later.
- It needs such a name only if your text refers to it.
- In the Eq file that `skeleton.py` prints it is `NAME_argN`. Give `take.sh` `NAME_argN=WORD`, so that your file has no number.

**A changed code of an argument.** A *code* says what type an argument or a result has, and whether it may have no value; `tree/Types.antt` has all codes.

- Write `WORD_type = later (to (box int)) ⇒ _ ⇒ _ ⇒ _`, with `_` for each code that stays, including that of the result. The signatures are then printed with it.
- If the function is a name of `proofs.list`, its theorem is CONDITIONAL, since it may cover fewer arguments.
- For `take.sh`, change the line in the Eq file and leave the signatures.

### Where `put.sh` stops

It prints `STOP:` in these cases, among others:

- The printed file has no place for some names of your file. `put.sh` prints these names, and those that the file has.
- Two functions would have the same Eq file, such as `foo_bar` and `fooBar`, or a `lookup` of yours and GHC's. Rename yours.
- AnTT refuses the file.

## What the tool writes by itself

Begin with an empty folder HANDS. `put.sh` then runs `writes.py` for:

1. each function that you named;
2. each loop that these reach and that has no file here or in `library/`;
3. each other function of your program that is named by a caller written by the tool, so that its text, with all its cases, does not become a part of the clause of each caller. Such a function gets no file where another function has a file of that name, or where it throws an exception directly: its text stays in its callers, which may have excluded that.

AnTT checks what it writes. For each function it prints a `note:`, either `the tool wrote the file of NAME`, or `no file for NAME` and why. `no answer` there means a limit of memory or time, which says nothing about the function. A function whose type the tool does not support gets a different note, and a method that GHC generated gets none.

**In parts.** With `UNTIL=SECONDS` in the environment `put.sh` ends after that time, with status 75, and the same call continues from there. If anything that the files are made from has changed since, it begins again.

### What it tries, in this order

1. **Recursion along a constructor.** Each call gets a part of an argument that the clause has just taken apart: the rest of a list, a subtree, `n` where the argument was `suc n`. Such a file is like a handwritten one, except for its first line, `-- by tool: NAME`, and for its names. A test that an earlier test decides is left out, so that an exception after it does not count.
2. **By steps,** where no part of an argument is passed on, but the tests before each call show that something decreases:
   - a number that is divided, counted down, or counted up to a literal (`n / 10` after `n >= 10`, `p + 1` after `p < 32`);
   - a list that a callee shortened (`break`, `dropWhile`, `filter`, a loop of the program).

   The function has a value then, and its theorem holds without a condition.
3. **`partial`,** where AnTT refuses that file, or an exception is left in it. Then the plain function may be `throws` at some arguments, and the theorem says nothing there.
4. **`rounds`,** where nothing is found to decrease either.
   - The number of rounds is one more than the size of the arguments, including the free variables of a loop, plus the number at which a test on what the calls change has a different outcome, such as 32 for `n >= 32`; of several such tests, the one farthest from 0.
   - The size of a list is its number of elements, whatever these are, so a loop over a list of lists can need more rounds. Where there are too few the theorem says nothing, so check whether they are enough.
   - Each caller of such a function gets `partial`, and is `throws` where those rounds run out.

The `note:` says whether `partial` or `rounds` was used. For a function that is `throws` where some rounds run out it names the function with these rounds. If a limit of memory or time was reached, the tool uses neither `partial` nor `rounds`, since the stronger version may still be right.

**The names in a file by steps:**

- `NAME_turn go ..` is the function with `go` for its calls. Read this one.
- `NAME-eq` says that `NAME` is `NAME_turn NAME`. Use it in a proof about the function.
- `NAME_upto n` is at most n turns, and `NAME` takes one more than the size of its arguments.
- `NAME-shorter`, for a list, is a lemma that the result of the callee is not longer than its argument. It follows the lines of the callee's plain function, so a callee whose recursion is also by steps has none.

### What it writes says what the Core does

No spec says what the function should do. If the program is wrong, so is the plain function, and the theorem is true.

- `prove.sh` prints `NO SPEC for NAME` for such a function of `proofs.list`, and for one whose plain function you wrote with a call to such a one in it, even one of `library/`. It counts the tree separately.
- It goes by the names, so do not name a variable of a plain function like such a function.
- It does not check a handwritten theorem after a `#`.
- What you can do: read the plain function in `DIR/written/`, state its [properties](#properties), or let a caller specify what it should be.

An example is an `insert` with a planted mistake: it goes left where it should go right.

- AnTT accepted the tool's file and the theorem, and `compare.sh` found no difference from GHC, since both sides come from the same wrong text.
- QuickCheck found a counterexample to one of the two properties that call `insert`, *stays ordered*.
- AnTT refused the proof of that property. It accepts this proof for the right `insert`, both with the tool's file and with the handwritten one.

### If you want a different text

The tool's file is made each time and is not kept. To change it, copy it into HANDS. Its first line stays `-- by tool:` until you have read the plain function and it is what you want: with `-- by hand:` there, the kit treats it as yours. `WRITES=no` in the environment turns the tool off.

## Keep a proof

1. Put the hand files into `checked/proofs/TREE/`, the Haskell into `checked/programs/`, and a line `TREE MODULE NAME..` into `checked/proofs.list`.
2. Run `./make.sh trees`, and then `checked/prove.sh TREE`. After a change of something that all trees are made from, `./make.sh -1 TREE` makes only this tree for `prove.sh`; `./make.sh trees` makes it again with the others.
3. The first time, `prove.sh` ends with an error and prints `NEW:` for each theorem, and for each definition that a theorem names. Read them, and run `checked/prove.sh accept TREE`: this records in `checked/definitions.record` that they were read.

[DEVELOPING.md](../DEVELOPING.md#a-new-program-with-a-proof) has these steps with those for the tests.

**Where `prove.sh` stops later:**

- `CHANGED:` one of these texts is different. Read it and accept it, as in step 3.
- *After a change in `trusted/`,* or in a file of `checked/tree/` that gives a statement its meaning, it stops before the first tree and names the file. Read what has changed, and run `checked/prove.sh accept kit`.
- *If a step of `make.sh` before the trees is out of date,* it stops at once.

### A case for each theorem

`prove.sh` needs a **case** for each NAME: values at which all premises of its theorem hold at once, with thunks for them. It generates one from the simplest values, 0, `[]`, and a constant function. If AnTT refuses `CaseNAME.antt`, the theorem says nothing there, since `ok` is false or a `partial` function has no value. Then:

- Write values into `checked/cases.list`, `TREE NAME VALUE..`, in Haskell.
- If there are none, the theorem says nothing.
- If you cannot tell, write `TREE NAME NO CASE: REASON` there. `prove.sh` prints it and counts the tree separately, not among the proved ones.

It also counts a tree separately if a theorem holds only under a condition on GHC, such as that of a function that calls `insert` of `Data.Map`: see `programs/Marked.hs`, and `marks` in `codes.py`.

### A handwritten theorem

The theorem that a tree is made for, such as `sums-final`, is given after a `#` in the line, `# MODULE.THEOREM MODULE.CASE`, with a use of it as its case, `proofs/sums/SumsCase.antt`.

- At first `prove.sh` prints that it `has no line in statements.record yet`. `checked/prove.sh accept TREE` records its statement once you have read it.
- If its premises are claims about other functions that the tree does not prove, write `conditional` instead of the case: the tree then does not count as proved. Today `symbols` is the only such tree.

### A second version of a function

The program may contain a second version of a function if the kit does not support the original: `zip [1 ..] xs`, with the infinite list first, becomes `zip [1 .. genericLength xs] xs`, as in `programs/WaterBill.hs`.

1. Put the original version into `checked/versions/NAME.hs`, a program that compares both on many inputs, such as `versions/waterBill.hs`.
   - It ends with an error if the two differ.
   - Otherwise its last line is `the same on N texts, with M different answers`, with a word of yours for `texts`. Without any texts, or with fewer than two different answers, nothing counts as tested.
2. Give it a separate line in `checks.list`, like that of `waterBill`, which is called `testedWaterBill`.
3. End the line in `proofs.list` with `tested NAME`.

`checked/tested.sh NAME` runs it, and so does `prove.sh`, which reports that this step of the tree is tested and not proved, and counts the tree separately.

## What refusals mean

| Message | Usual meaning |
|---|---|
| "the run is too long to show" | see [below](#a-run-that-is-too-long-to-show) |
| `unfinished` in a clause | a wrong code, or a loop or lambda without an entry; see [below](#unfinished-in-a-clause) |
| `throws` in a clause | an exception in the Core, or the `ok` of a callee: find what refutes it, or else put it into `ok` |
| "refused" at `start.sh` | the plugin or the kit does not support it, such as a class over a type constructor: report it |
| "rules by hand" at `start.sh` | the module has a `RULES` pragma: remove it, also in the program that you run |
| `call .. F` left in the goal | the `unfolding` line lacks a plain function |
| `/` or `%` of integers | `grind integers` |
| `NoProofFound` | read what it advises: usually a name for the `unfolding` line |

For a function that `put.sh` makes, `DIR/out/EqNAME.put` has all output of `skeleton.py` and `clause.py`.

**Not covered** is what the page on limits lists under [What Prattle refuses](../LIMITS.md#what-prattle-refuses), and strict fields filled at a type variable. A function that is passed on and calls the function around it is covered where its callee is `partial`.

### A run that is too long to show

It usually has one of two causes:

- *A loop over an unknown list or number has no entry.* Prove that callee or loop first.
- *The function has many cases, or many tests one after the other,* each of which can double what comes after it. State `NAME-is` yourself with the plain function on the right and prove it by cases, as in `proofs/machine/compute.antt`.

To see where your text differs from the clause:

1. Copy the Eq file to `Sides.antt` beside it, with `mod Sides where` and a line in `Lib.antt`.
2. Write `lhs G x = NAME_body G x` and `rhs G x = ..`, with their signatures, at its end.
3. Compare what `antt nf src/Sides.antt lhs` and `rhs` print, in `DIR/antt`. If that is too long as well, replace the callees by variables.

### `unfinished` in a clause

The lines with `why` below it say what the machine needed there and what it found. Read the notes of `skeleton.py` too. In three places the word is not an error:

- `cond (ltb e 256) (gives e) unfinished` only tests whether a word is in range: prove it, usually by `grind`.
- After a test on the result of a callee, `some_value (genericLength ..)` or `elim (genericLength ..) [ gives x ↦ .. | .. ]`, the run could not yet choose between two entries of a loop, and the message says so. Prove that the callee `gives` a value, by induction, and rewrite with that.
- A strict field that is filled by a test, such as `width >= 1`, appears as `elim (.. .make 0 xs) [ | none ↦ unfinished | some x ↦ gives x ]`, whose first case does not happen.

## The theorem

`NAME-machine`, printed for you, says: for any arguments, each with a thunk on which the machine reaches it, and `ok` true, the machine on the Core reaches the value of the plain function.

- An argument is a value of AnTT, so it is finite and has a value in each part, and a function argument has such a value everywhere. Only a list for which the plain function takes an `OpenList` may be [infinite](#infinite-lists). `prove.sh` prints this for each theorem.
- With the word `partial` or `rounds` there is no `NAME-machine` but only `NAME-right`: `Computes NAME TYPE F`, where F gives an outcome. Where the outcome is `throws`, the theorem says nothing.

## The plain function

- It calls the plain function of a callee.
- Each local loop has a section above the function; what is free in the loop is a variable there.
- An argument that may stay unevaluated and may fail there is `later (to ..)`; one that cannot keeps its plain code. To change one:
  1. write it in `NAME_type`;
  2. give it `Outcome` in the signatures of `NAME`, `NAME-is` and `NAME-machine`;
  3. run `clause.py .. again`.
- A callee with type variables that is used at one closed type is read at that type. Any other has its entry printed at the types of its uses, see [Loops of GHC's library](#loops-of-ghcs-library). Only an entry of another form is written by hand, as in `proofs/total/total.antt` for a `foldr` whose function may have no value.

**Numbers:**

- *`Integer`* where the prototype subtracts: nothing more is needed.
- *`Natural`* for counts: a subtraction leaves `cond (ltb n 1) throws ..`, which the guard before it refutes, or else its test goes into `ok`. Where the guard is `n == 0`, `count-down` of `Cases.antt` removes both at `suc n`.
- *`Int`* for its limits: the clause has `wrap_int (x +ℤ y)`, and `wrap_int-same _ grind` removes it where the sum fits. Or unfold `wrap_int` and let `grind` determine what an overflow does.

**Bounds.** With `Int` or `Word8`, `good` contains the bounds of the arguments, and a variable that is free in a loop has its bound as `x-in`.

- `good` does not contain the bounds of numbers in a list that is a field of a type of yours, and each recursive call must show them again.
- If nothing is known about a list of bytes that a function argument returned, and the function does no arithmetic on them, add the word `unbounded`. `good` then has no bounds, not in its loops either, and the theorem is the same (`proofs/rests/times.antt`).

## Loops by turns

For a loop that iterates until something is found. Example: `programs/Walk.hs`, `proofs/walk/`. You write one turn as a plain function: `done r`, `again args`, or `then_ args λ r. ..` where something is done with the result of the call; a turn has at most one recursive call.

| Part | What it is |
|---|---|
| `limit` | how many turns are enough |
| `stop` | any value |
| `ok` | where termination depends on a path of places: `short next n place`, with `next : A → Option A`, `none` at the end |
| `follows` (you add it) | `next` of the old place is the new one |
| `enough` | `along-path turn place next follows n xs grind`; or `ends-by` with a number that decreases |
| `keeps` | the next arguments are good again: `short-next` for `ok`, then `grind` |
| `turned` | the clause is the turn; usually `grind` |

- **The caller** shows that its path is short: `short-by next measure n low falls`. The number is below n from the second place on, and decreases from there.
- **Facts about results:** `loop-gives turn stop P Q each n s enough p`, where `each` says what one turn does with P: `after-cond` splits it at the test. `enough` is your lemma, so nothing is required of `stop`.

**A loop that terminates because each step leaves less of its input,** such as `many`, needs no turns. Example: `programs/Steps.hs`, `proofs/steps/many.antt`, `everything.antt`.

- Its plain function is `repeated step n xs`, at most n steps, with n above the length of the input. Its `size` is that length.
- `ok` is `shortens step n xs`: a step that succeeds leaves less than it was given, at the places that the loop reaches and not at every input.
- A caller at a known step shows this by induction, and its theorem has no such premise.

## Loops without a known bound

A loop over any `Integral` may not terminate: that depends on the instance. For such a function the word is `rounds`, instead of `turns` or a `size`. Examples: `library/gcd.antt`, `library/powImpl.antt`; a caller at a known instance: `proofs/powers/shared.antt`, `power.antt`.

- **`NAME_upto n`**: the result of at most n rounds, as an outcome: `throws` for 0, and for `suc n` the clause with `NAME_upto n` instead of `G`. `NAME-more` is then just `NAME-is (NAME_upto n) ..`. AnTT proves by induction on n that each `NAME_upto n` is right (`Rounds.antt`); nothing has to decrease, and there is no `ok`.
- **`NAME_rounds`**: the number of rounds for these arguments, any number: `NAME` is `NAME_upto` of this number. Where it is too small, `NAME` is `throws` and its theorem says nothing.
- **A caller** at a known instance proves that the rounds are enough, by an induction which shows that `NAME_upto k` is `gives` of a plain function that you write for the loop.

## Recursive and mutually recursive types

- **Mutually recursive types** are printed as one group, each with a separate relation and a separate count `.._nodes`. All must have the same type variables in the same order. Examples: `programs/Group.hs`, `programs/GroupOf.hs`.
- **The counts.** `start.sh` prints for each type a count `.._nodes`: use it as `size` and name it in the `unfolding` line; `calls .. omega refl` then gives each part. For a function with a type variable the counts take `Vars` first: `decls_nodes Vars x`.
- **If AnTT has the types already,** say so in a file beside the program: `FILE.kinds`, with a line `TYPE MODULE [CONSTRUCTOR=NAME ..]` for each, as in `machine/Machine.kinds`. Then the plain function may be a function that is already there, and `solves` is one clause for each constructor. Read the list `.. in AnTT:` that `start.sh` prints: it says which constructor corresponds to which.
- **A type inside a list of itself** does not exist in AnTT. A list, `Maybe` or pair that contains the type gets a copy, such as `ExprList` for `[Expr]`, with `of_exprList` to the list. Write the plain function by `mutual` recursion on type and copy.

**A callee that is given the function being proved:**

- *`map` and similar functions:* print it with `skeleton.py DIR map partial` first, and prove by recursion on the copy that all its calls together give the plain list. See `proofs/eval/`.
- *`traverse`, `mapM` or a `foldr` of yours:* copy `proofs/walked/foldr.antt`, which is `foldr` with `partial`. Every use of `foldr` in the program then gives an outcome, even one whose function has a value, such as `foldr (λ x y. gives (x + y)) 0 ns`: show by induction that it is `gives` of a plain value. The clause may be too long to show: state it by hand, by the constructors, as in `proofs/walked/total.antt`.
- *A callee of yours,* such as `times k thinned x`, is printed with `partial` too. The function is then good only at smaller arguments, so prove that the callee calls its function at no others: `near` in `proofs/handed/thinned.antt`.

## Characters and strings

- **A `Char` is a number in AnTT,** `ℕ`, and a `String` is `List ℕ`: `'z'` is 122. The relation says that the number is at most 0x10FFFF, so a function whose result has a character has a value there. Examples: `programs/Letters.hs`, `proofs/letters/`.
- **Tests:** `==`, `<`, `isAsciiUpper` and similar tests appear as `eqb`, `ltb`, `leb`. `isDigit` appears as one comparison of words: `rw (digit-test c grind) ..` of `Chars.antt` turns it into `is_digit`.
- **A function that calculates with the number of a character,** like `isDigit` and `ord`, needs the bound of its arguments: add the word `chars` (`-- by hand: digits chars`), and `good` contains it, with `unfolding fine fits fits_with`.
  - `good` is the last argument of `NAME-solves`: it says that the condition `NAME_ok` holds for the arguments, and that they are within their bounds.
  - Without the word, `good` says nothing about characters.
- **Categories.** `isAlpha`, `isUpper`, `isLower`, `isAlphaNum`, `isPrint`, `isControl`, and `isSpace` above the character 0x377, read GHC's table of Unicode, which has a value at every character. `isAsciiUpper`, `isAsciiLower` and `isDigit` do not.
  - In AnTT the number of a category is `category_number c`, the decision tree of GHC's source, in `library/lookup_bitmap.antt`; `category_number-below` says that it is below 30.
  - `isAlpha` has a plain function that uses it, `library/isAlpha.antt`, and `programs/Alpha.hs` uses that. Copy the file for another of these functions.

## Operations on bits, and wide numbers

- **Types:** `Word16`, `Word32`, `Word64` and `Word` are numbers of AnTT, like `Word8`, and `good` has their bounds; `Int64` is like `Int`. `Int8`, `Int16` and `Int32` have no code. Examples: `programs/Bits.hs`, `proofs/bits/`.
- **What a clause has:** `bit_and`, `bit_or`, `bit_xor` of AnTT, a shift as `x / 16` or `x * 16 % 256`, and a shift by an unknown distance as `x / 2 ^ i`. Its literals are computed.
- **Lemmas.** The printed file imports these where a program needs them; the others are in `native.Bits`.
  - A mask is a remainder: `rw (bit_and-two-pow-sub-one 5 x) ..` turns `bit_and x 31` into `x % 32`.
  - A bitwise or of parts that share no digit is their sum: `mul-two-pow-bit_or 8 a b low : bit_or (a * 256) b ≡ a * 256 + b`, with `low : b < 256`.
  - The bound of a result: `bit_or-lt-two-pow 8`, `bit_xor-lt-two-pow 64`.
- **`fromIntegral`** leaves `word_of (wrap_int ..)`, which `word_of-twice x low` and `word_of-same x low` of `Bits.antt` remove. For an unknown distance the clause has a test `eqb (2 ^ i) 0`: use `power-test i`.
- **`popCount`, `countLeadingZeros` and `countTrailingZeros`** are computed by a test of each digit, so a clause has up to 64 of them; no theorem over one has been proved yet.
- **An unchecked shift by the width or more, or by less than 0, is an exception,** since GHC does not define its result: `ok` has to exclude it. `shiftL` and `shiftR` have a result from the width on, as in GHC: 0, or -1 for `shiftR` of a negative number. A negative distance is an exception in GHC too.

## Type classes

**A dictionary** is an argument like any other: a tuple of the superclasses and the methods of the class, each a plain function. In a function with `Eq a` the first argument `d` has `==` as `d.0` and `/=` as `d.1`. A theorem holds for every dictionary whose methods have these plain functions. Examples: `library/lookup.antt`, `programs/Keys.hs`, `proofs/keys/`.

| Class | Where the methods are |
|---|---|
| `Eq` | `d.0` is `==`, `d.1` is `/=` |
| `Ord` | `d.0` is `Eq`, then `compare`, `<`, `<=`, `>`, `>=`, `max`, `min`, `d.1` to `d.7` |
| `Integral` | `d.0` is `Real`, which has `Num` as `d.0.0`, `Ord` as `d.0.1` and so `Eq` as `d.0.1.0`; `d.1` is `Enum`; `d.2` to `d.8` are `quot`, `rem`, `div`, `mod`, `quotRem`, `divMod`, `toInteger` |

- **At a known instance** of `Ord`, name the dictionary, as in `ord_list_int_dict.1 x y`. Examples: `programs/Order.hs`, `proofs/order/`; `ordCard.antt` states an instance.
- **`Enum` of `Integer` and `Natural`:** a list by `enumFrom` or `enumFromThen` is infinite, so it is `throws` in the dictionary and nothing is said about it. Only `enumFromThen` of `Natural` downwards is finite and has a value. Where the method is taken out of a known instance, as in `take n [m ..]`, see [Infinite lists](#infinite-lists).
- **A hand file with only its first line** takes the clause as the plain function, if every path through it ends in a value. The theorem then says what the Core does, in the terms of AnTT, and a mistake in the program is on both sides of it; `prove.sh` reports this for such a NAME. Let a caller specify what it should be, as `sevens` does for `sevenFirst` in `proofs/steps/`.

**Instances:**

- An instance gets a file without a handwritten line where its clause has a value. It is named by the instance or by class and type: `eqChar_dict`, `eqCard_dict`, `eq_list_char_dict`.
- **Its text is made from the Core, so it says what the instance does and not what it should do.** To state an instance yourself, write a hand file for it, `-- by hand: z`$fPricedCard open`, as in `proofs/keys/pricedCard.antt`. `put.sh` prints a `note:` for each instance of the program that has no handwritten statement.
- To show that an instance satisfies its class, prove a function without an argument that uses it, such as `closedBest`: its theorem has no premise.

**Methods:**

- A recursive method has a hand file under the instance and the method, `-- by hand: Classes`$fEqList.==`; its names begin with `eqList_eq`.
- A method with an additional type variable, such as `fmap`, has no code, and neither has a superclass or a method whose type Prattle refuses. In the dictionary it is `later (to unit)`: nothing is said about it, and no plain function can use it.
- **A method of `Num`, `Integral`, `Enum` and the like may throw,** such as `-` of `Natural` below 0, so it gives an `Outcome` in every instance. Examples: `programs/Numbers.hs`, `proofs/numbers/totalInt.antt`, `lessNatural.antt`.
  - Print a function over any `Num` with `partial`: its plain function gives an outcome too, `total d (x ∷ xs) = on (total d xs) λ r. d.0 x r`, and where that is `throws` its theorem says nothing.
  - A caller at a known instance has a value: it proves by induction that the outcome is `gives` of its plain function, or has an `ok`.
- A class over a type constructor is refused as a constraint of a function that gets a file. Where a method is taken out of a known instance, such as `elem` of `Foldable` at lists, the run continues into it.

**A clause that is too long to show** is written to `out/EqNAME.long`, with every name unfolded. The operations on integers have wrong values there, so take the numbers and the tests from the program. Then state `NAME-is` by hand, with the callees by their names, and prove it by `sym refl`: `proofs/linker/meaningIn.antt`. If you write `refl` instead, `clause.py .. again`, which `put.sh` runs too, treats your statement as one that it printed and overwrites it with the clause.

## Loops of GHC's library

These have their hand files in `library/`:

| Group | Functions |
|---|---|
| lists | `++`, `map`, `foldr`, `foldr1`, `length`, `filter`, `break`, `dropWhile`, `zip`, `reverse`, `elem`, `lookup`, `take` (its loop `unsafeTake`), `drop`, `splitAt`, `takeWhile`, `replicate`, `zipWith`, `init`, `span`, `unzip`, `transpose`, `nub`, `nubBy` and its loop `elem_by`, `intersperse`, `intercalate`, `mapMaybe`, `scanl`, `scanl'`, `insertBy`, `rights`, `genericLength`, `genericTake` |
| comparisons | `==` and `compare` on lists, `isPrefixOf`, `stripPrefix`, `==` against a string literal |
| texts | `lines`, `unlines`, `unwords`; `show` of `Int`, `Integer`, `Natural` and of lists, but not of a `String`, whose loop ``Show`showLitString`` has no file |
| ranges | `[m .. n]` and `[a, b .. c]` of `Int`; `[a, b .. c]` of `Integer` and `Natural` |
| numbers | `gcd` and `^` over any `Integral` |
| [infinite lists](#infinite-lists) | `repeat`, `iterate`, `cycle`; `[n ..]` of `Integer` and `Natural`, `[a, b ..]` of `Integer`; and `take`, `takeWhile`, `map`, `++` and `zip` over such a list, for `++` and `zip` as the second one |

These files name no type, and AnTT proves them again at the types of each program, without any text from you. The printed file gives each caller an entry at the types at which it uses them, and `put.sh` adds their files.

**Notes on some of them:**

- *`++`:* `library/append.antt` has the word `open`, so that a clause has `xs ++ ys` for it.
- *`init`* is good where its list is not empty: the `ok` of a caller has to say so if its tests do not.
- *`[a, b .. c]`* is good where it is finite, so not for `a == b` and `a <= c`: see `proofs/ranges/stepped.antt`.
- *`genericLength` and `genericTake`* give an outcome, since their arithmetic is that of an instance: a caller at a known instance proves that it is `gives` of a plain function.
- *`scanl'`* evaluates its accumulator, so its file is used only where the program uses it at one known type. At two types nothing guarantees that such a value is ever evaluated, and `put.sh` says so.
- *`foldr1`* gives an outcome, since a type variable has no value for the empty list: a caller proves that it is `gives` of a plain function, see `proofs/ranges/joinedBy.antt`.
- *`gcd` and `^`* give an outcome too: a caller proves that their rounds are enough, see [Loops without a known bound](#loops-without-a-known-bound).
- *`sort`, `sortBy` and `sortOn`* have no file, and the tool writes none. `foldr (insertBy order) []` gives the same list as `sortBy order` for a lawful order, but more slowly if the list is long.

**Examples,** each with a folder in `proofs/`: `programs/Twice.hs`, `Lists.hs`, `Shown.hs`, `Ranges.hs`, `Plan.hs`; `Usual.hs`, where `foldr` and `length` are reached through `Foldable`.

**In a module of yours** use one with a type variable at a type too, as the printed files do, after the imports of the names in it: `from Deep.EqElem (with_var (List ℕ) no_vars) (with_rel (rel (list (box char))) no_rels) use elem`.

### Another loop

Write its hand file, `-- by hand: List`reverse`, without a type in it, and it is handled in the same way.

- A file that is good for every program belongs in `library/`. A file there names no type of a program, or it would serve only that program: `tests/Stopped.hs` uses some of these loops at two types each.
- The file of a loop with a class constraint has to be there: only then are the types of its dictionaries among those of the program. You recognise it by the message of `put.sh`, `its type has no form for writes.py`. Then:
  1. Put only its first line into `library/`, such as `-- by hand: Data_OldList`genericDrop partial`.
  2. Run `start.sh`, `put.sh`, and `python3 checked/writes.py DIR 'Data_OldList`genericDrop' partial`.
  3. The text that this leaves in `DIR/written/` goes into the file of `library/`, with that first line, and with `_` for each type in it.
- The file of a loop that evaluates a value of a type variable has the word `known` in its first line, such as `library/scanl_.antt`.

### Loops in a clause

- **A loop may be reached through a method of a known instance,** such as `foldr` by `and`, `concat` and `sequence`, and what such a method passes on gets an entry too, as `NAME_argN`. Your text may have to name it: read the clause. Example: `programs/Folds.hs`, `proofs/folds/`.
- **A loop that is used at two types** has the names of its second type with a 2: `lenAcc xs n` and `lenAcc2 ys n`. The run uses the entry whose type fits the arguments. Where it uses the wrong one, the clause has `unfinished`: put one of the uses into a separate function, with a signature.
- **The types at which a loop is used** may be guessed by `infer.py`, from the number of fields of a constructor. If the guess is wrong, AnTT refuses the file.
- **To unfold `foldr`** where the types are known, write `unfolding foldr Deep.EqFoldrOf.foldr_go`.
- **`foldl'`, `sum` and `product`** appear as a `foldr` over functions, `foldr (f_arg3 f_arg1) f_arg2 xs z`, with one entry for your step, one for that of `foldl'` and one for `id`. Examples: `programs/Lefts.hs`, `proofs/lefts/`.
  1. `from-left` of `Lefts.antt` turns it into `foldl f_arg1 z xs`, with both of its equations `refl` where `foldr Deep.EqFoldrOf.foldr_go` and the entries for `foldl'` and `id` are unfolded.
  2. Then prove by induction, over any accumulator, what the fold is.

  The accumulator has to have a known type: at a type variable the clause has `unfinished`, since nothing guarantees that such a value is ever evaluated.

## Infinite lists

A function may make an infinite list inside and use a prefix of it: `zip times [0 ..]`, `take n (s ++ repeat ' ')`, `takeWhile (< n) (iterate (* 2) 1)`. In file names and code they are called *endless*. Examples: `programs/Endless.hs`, `proofs/endless/`; `readTime` in `programs/Payslip.hs`.

**Usually there is nothing to do.** `start.sh` finds in the Core which functions reach such a list. These get the word `endless`, and for their callees the files `library/.._endless.antt` are used. Then often the first line is enough, as in `padded.antt` and `numbered.antt`. A caller of `replicate` needs no such word, since the infinite list stays inside `replicate`.

**In AnTT** a list that may be infinite has the type `OpenList A` of `tree/Open.antt`, and in a type written by hand the code `endless`:

| Value | What it is |
|---|---|
| `endless s` | the infinite list whose elements are `s 0`, `s 1` and so on; a theorem about it is about all of them |
| `said c` | the known part of a list: `ended`; `cell x c`, an element and more; or `stops x b`, an element, and nothing is said about what follows it |

**What stays refused:** `filter`, `zipWith`, `drop`, `dropWhile` and `!!` over such a list, and `zip` with it as the first one. `checked/refused/Unending.hs` has an example of each. A function that gives a callee both an infinite list and a finite one gets a `note:`; put one of the uses into a separate function.

**What to write by hand:**

- *A function of the program that takes such a list* says so in its type, and has the word `endless` in its first line: `firstAbove_type = _ ⇒ endless ⇒ _`. A function that returns such a list has the type `_ ⇒ to endless` automatically, if each path through its text makes an element first.
- *A recursion that returns one,* such as `countFrom` or a local `xs = 1 : map (* 2) xs`, has `NAME-more` instead of `size` and `solves`. There `NAME_after n` stands for the recursive calls. It is the part of the list that is known after n rounds, and you show that the clause gives the part known after more than n rounds: `(suc n, omega, NAME-is (NAME_after n) x)`. See `countFrom.antt` and `powers.antt`. The tool does not write this form: it gives such a function `rounds`, whose theorem says little.
- *A search,* `takeWhile` or `firstAbove`, terminates only where something is found, so its `ok` is false for `endless s`. Its caller gets the word `within`, and says in `NAME_rounds` how many elements are enough. In the clause the list is `open-cut n (endless s)`; prove it by induction on n, with `cut-next`. See `above.antt`, and `powersBelow.antt`, where `twice-enough` says that the count in the plain function is enough.

**Words in the first line,** beside `endless` and `within`:

- `open`: the plain function is an abbreviation, so in a caller it is visible that the list is infinite. Without it `has n (..)` stays in the caller's clause.
- `sized`: a function that returns such a list but recurs on another argument, such as `++`, has `size` and `solves` after all.
- `map=0`: use for `map` the file for finite lists. This is chosen automatically where the list that `map` is given is finite. `plus_plus=1` uses the file for `xs' = xs ++ xs'`, `library/append_endless1.antt`.

`good` has no bounds for the elements of such a list. If a clause has `unfinished` for the rest of a list, `put.sh` prints a `note:` and takes no plain function from the clause.

## Functions as arguments

- **An argument that is a function** has the code `pure`: it has a value at each argument, and is a plain AnTT function. The caller has to show this.
- **A lambda, or another function that is passed on,** has a section `NAME_argN` in the caller's file, with its plain function filled in.
  - If its clause has tests with a value at each end, it gets its plain function automatically, `cond x1 false true`.
  - If it calls a function that gives an outcome, as in `map (gcd 6) ns`, its plain function stays a hole: write it and the proof `NAME_arg1-same`, see `proofs/powers/sharedWith6.antt`.
  - If no clause names it, since the run uses its text, it needs no plain function: `NAME_argN_ok = false` and `NAME_argN-same good xs in_ = absurd cc` fill its holes, as in `library/integerToString.antt`.
- **A callee that is given fewer arguments than it takes** is entered by `NAME-early`, and `ok` then covers only these first arguments: `NAME_early_ok`.
  - A method counts as such a callee, since its instance names it without arguments.
  - If its `ok` has to cover all arguments, write `NAME_ok` in the hand file: then there is no `NAME-early`, and a caller has an entry for it where it gives all arguments (`proofs/steps/many.antt`).
- **If a function that is passed on may throw,** print with `partial`: the plain function then gives an `Outcome`, in its signature and in `F`. In the printed file `NAME_F` is the plain function as an outcome, and `F` is short for it in the messages and in this text.
- **A list comprehension with two generators,** `[x + y | x <- xs, y <- ys]`, passes its outer loop to the inner one: print the function itself with `partial`, as in `proofs/payslipprogram/timesOfDay.antt`. The tool writes no file for it.

## Strict fields

A constructor evaluates its strict fields, so where a field throws the clause has `throws`, whether or not the field is used: `share` in `programs/Strict.hs`, whose `ok` requires that the divisor is not 0.

- The arguments of a theorem have values, so it says nothing about an argument that throws, unless its code is `later ..`.
- A strict field whose type is a type variable, and that the function fills, gives `unfinished`: nothing guarantees that a value of such a type is ever evaluated.

## Properties

A property is a claim about a program, written in Haskell. The words for claims are in `checked/properties/Say.hs`; the README has [an example, and explains what its theorem means](../README.md#a-property). For these commands cabal has to have built the test program once:

```sh
checked/properties.sh Tree        # what the tests say of each property of Tree, and whether it is proved, or why not
checked/properties.sh wrong Tree  # wrong versions of the program, each of which a property has to notice, unless its line gives a reason
checked/play/play.sh WaterBill    # the program, its wish and its properties, to play with
```

The last one is for people who know no Haskell: it opens a program with the wish of the customer and these properties, and says what can be typed; `Loan` and the names in `scenarios/` work too.

### Write them

**Who.** The properties of a new program are written before its code, by an author who has seen none of it. This does not apply to a small function that tests one part of the kit.

**Where.**

- For `checked/programs/M.hs` use the file `checked/properties/MProps.hs`: `module MProps where`, with `import M` and `import Say`. Example: `properties/OrderProps.hs`.
- If the module of properties has a different name from the program, such as `BezoutProps.hs` for `Gcd.hs`, it has a line in `properties/of.sh`.
- A program without properties has a line with the reason in `properties/without.list`.
- A property is a function `p_NAME :: A -> B -> Say` with a signature on one line; it is claimed for all arguments.
- Its helpers are functions of the same file. A helper that gives a `Say` and that no property uses is assumed to be a property with a wrong name.

**The words.** A property gives a claim, `Say`, whose verdict is `No`, `Unknown` or `Yes`.

- `is b` makes a claim of a `Bool`; `==>` is *if .. then*, `/\` is *and*.
- `each xs (\x -> ..)` claims what follows the arrow for each `x` with `Member x xs` (`properties/tree/Claim.antt`). One `each` inside of another is refused: a lambda inside of one that is passed on gets no entry.
- These four can be used in a property that is to be proved. *Not yet supported there:* `\/`, `oneOf`, `every`, `some`, `tested` and `.:`.

**What.** Three or four properties that together nearly say what the function is for, such as *in order, and the same elements as often*. None repeats the code of the program.

**How.**

- Take what a property is about as an argument and leave `every` out: it never gives `Yes`, so a property that says no more than `every ..` is `silent`.
- Write a premise as `is .. ==> is ..`, one for each property, so that the count of tests that satisfied it refers to one premise.
- Do not write it as an arm `is True` of a `case` or an `if`: a test that ends there counts as one that checked the conclusion, and the property may pass without any that did. `properties.sh` puts a note after such a property. It puts none where an equation or a guard of a function has `= is True`, for which the same holds.
- If the premise is satisfied too rarely, build the argument out of others, as `p_fewestLines` takes the lines and joins them to words.
- If a name of `Say` is also one of the program, hide it.
- When you change a claim and the old one was not false, keep the old text as a test under a separate name, unless a wrong version shows that another property rejects everything that it rejected.

### Write versions of the program that test them

- **Wrong ones,** five or more, in `properties/wrong/M.txt`. One that passes shows what the properties do not say. A line is `NAME<tab>TEXT<tab>TEXT INSTEAD` (`properties/wrong.py`). For a program that is not in this repository it is `NAME<tab>@LINE:WORD<tab>TEXT INSTEAD`, WORD being one name, number, operator or bracket, so that the program's text is not quoted. A module of properties without wrong versions has a line with the reason in `properties/wrong/without.list`.
- **Allowed ones,** in `properties/allowed/M.txt`: versions that behave differently and that the purpose allows. A line is `NAME<tab>TEXT<tab>TEXT INSTEAD<tab>WHY<tab>EXAMPLE`, EXAMPLE being an expression that has a different value there. `properties.sh allowed M` requires every property to accept them, since a property that rejects one insists on a detail of the program.

### Test them

Run `checked/properties.sh M`, then `checked/properties.sh wrong M`. Generators are made from the types; a data type of the program has to be exported with its constructors. The first command prints one of these for each property. Without a mark, see [below](#marks), only `passed` is as expected.

| Result | Meaning |
|---|---|
| `passed` | no test refuted it |
| `FAILED` | refuted, with the smallest arguments found |
| `silent` | an answer is `Unknown` |
| `no answer` | a run is out of time or of memory: neither passed nor failed. If a test only takes too long, write `tested`, with the condition under which to test, before the entire claim; a premise would make the claim weaker |
| `idle` | no test satisfied the premise, or too few did, which under a small `COUNT` is decided by as few as ten tests; or the property has more than one `==>` in its text and its helpers, since it is then unknown which premise was satisfied |

### Prove them

1. **Keep out what you do not prove:** a line `-- not proved: REASON` above a property keeps it out of the tree.
2. **For the others** write a line `mprops ../properties/MProps` in `proofs.list`, and in `checked/proofs/mprops/` a hand file for each recursive helper, as for any function. A property needs one only where its plain function does not follow from its clause automatically, such as `p_lessNaturalBack` in `proofs/numbersprops/`: its clause has an exception after a test, which the proof refutes.
3. **Make the tree** with `checked/properties/tree.sh $MADE/trees/mprops MProps`, each time you change the proof. `antt/src/Says.antt` there has what each property says, `p_NAME_says`.
4. **Prove** `pub p_NAME-holds : (x : A) (y : B) → p_NAME_says x y` in `Holds.antt`.
5. **Read the theorem.** `Proved.antt` is then printed, with `p_NAME-cannot-fail`: the machine on the Core of the property reaches a verdict that is not `No`. `Stated.antt` states this again as `p_NAME-stated`, from the type that GHC gave to the property; this is the one to read.
6. **When AnTT accepts it,** run `./make.sh trees`. The two commands of the next paragraph need a tree that `make.sh` has finished, of the current texts.

**What is proved** is determined by AnTT, not by a name in a file:

- `checked/properties.sh M` checks whether AnTT accepts `Stated.antt` of the tree and what each theorem assumes.
- `checked/prove.sh mprops` does this without the cache and with both kernels, and needs a case for each property, as for any function.

**Special forms:**

- *Any `Ord`:* `p_NAME-holds : (d : OrdOf (Vars 0)) → OrdLaws d → ..`, with the premise only where the proof needs it; the theorem then has it too. See `proofs/orderprops/Holds.antt` and `properties/tree/Laws.antt`, which also proves the laws for the natural numbers.
  - Its case has to be an order that satisfies the laws, which the simplest values do not give: write one into `cases.list`, as for `p_largestThere` there, whose functions are constant.
  - `prove.sh` adds the proof of the laws and a use of `p_NAME-stated` at these values, and AnTT refuses them where a law fails.
- *Bounds:* after an argument whose type has a bound (a word, `Int`, `Char`, also inside a list or a pair) `p_NAME-holds` takes `fits CODE x ≡ true`, with the code that `p_NAME-machine` has for it. See `proofs/bitsprops/Holds.antt`.
- *Handwritten types and modules of the program* are included too: its file `.kinds`, and each module without a line `-- by hand:` that a text imports. The properties of a module that has no tree, or none with a handwritten text, use the texts of the first tree with a theorem about it, `MODULE:NAME` in `proofs.list`.
- *A helper with the same name as a function of the program* has the first line ``-- by hand: z`NAME``, in a file whose name no text of the program has.

**A law with two sides at every type,** such as that `++` is associative, cannot be a property with a proof here: `==` in it would be that of an unknown instance of `Eq`, which may give `False` for a list and itself, and there is no premise yet that rules this out. State it by hand; the law is still tested as a property.

1. Write the two sides as functions into a separate module, `programs/AppendAssocSides.hs`, and make a tree for them. Where a side uses one function at two types, give its second use a separate name, as `andThen` in `programs/MonadListSides.hs`.
2. `proofs/appendassoc/` has the rest: `Law.antt`, that the plain functions of both sides are equal, and `Both.antt`, that GHC's Core of both reaches the same value. The second is given after the `#` of the line in `proofs.list`, with its case.

### Marks

What fails stays, with its reason in a mark. A mark excuses only what it refers to, and none excuses a run that crashed. Without a mark a failure counts as *not as expected*.

| Where | Mark | What it is for |
|---|---|---|
| above a property | `-- not proved: REASON` | it has no proof |
| | `-- refuted: REASON` | it is false |
| | `-- refuted, which no test shows: REASON` | it is false, and the tests pass |
| | `-- no answer: REASON` | the run of the module stopped at this property; it excuses none of those after it |
| in `wrong/M.txt`, after a tab | `passes: REASON`, `no answer: REASON` | the properties accept this wrong version, or a run has no answer |
| in front of the module, for a function that `properties.sh others` changes | `-- free up to NUMBER: FUNCTION: REASON` | for at most this number of changes that no property has to refuse |
| | `-- fixed: FUNCTION: REASON` | the properties refuse every change, since there is one right answer |
| | `-- no answer: FUNCTION: REASON` | no change can be tried, or some have no answer in time |
| | `-- no answer up to NUMBER: FUNCTION: REASON` | the same, for at most this number |
| | `-- free: FUNCTION: REASON`, without a number | for a reader; it excuses nothing |

- Each mark in front of the module, except `fixed` and `free` without a number, excuses that not all changes of a function were tried in time.
- Above a property and in `wrong/M.txt` a run that was killed, exit 137, counts as out of memory.

## A whole prototype

For `prototype :: [Word8] -> ([Word8], Word8)`, `tree/Final.antt` has the last step. From `prototype-right` with an `ok` that is always `true` it makes the theorem that GHC's Core, on any input of bytes that is evaluated to its end, reaches the output and the exit status that the plain functions give, `Says`. The contract of a Rattle program can promise the same.

- **To begin,** copy `proofs/loanprogram/LoanFinal.antt` and `LoanCase.antt`, or `proofs/sums/`, where the program is small, and change the names.
- **The `ok` has to be `true` for a list of any length.** `length` of 2^64 bytes is 0 in the Core, so there is no such theorem about a prototype that divides by it.
- **One text of the plain functions** serves both halves: a handwritten module, `proofs/loanprogram/Shared.antt`, from which the crate of the Rattle program takes them, see [rattle/README.md](../rattle/README.md).
  - It can use each plain function of `library/` that the tree has, by `from Deep.EqLines use lines`, as `proofs/waterbillprogram/Shared.antt` does with `lines`, `break`, `eqString`, `elem` and `decimal`: then no proof is needed that a copy is the same.
  - The plain function in the hand file of `prototype` calls it, or is proved equal to it.
- **A flat plain function makes the proof of the Rattle program short:** its arguments are the variables of the program's loop, and it takes the same turns. Do not change its form further than the clause allows: where GHC's Core has a `foldr`, the proof here gets longer.
