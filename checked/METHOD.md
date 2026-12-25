# From a Haskell function to a theorem about the machine

This page says how to get AnTT to accept that GHC's Core of a total Haskell function, run on a small trusted machine, evaluates to the value of your plain AnTT function. First read `skills/antt/SKILL.md` of the Rattle repository. Run all commands from the top of this repository. Files named without `checked/` in front, such as `programs/Walk.hs`, `proofs/walk/`, `library/append.antt` or `machine/Machine.kinds`, are in `checked/`, and `Cases.antt` and similar files are in `checked/tree/`. `make.sh` has to have run once, and everything runs on the CPUs that `checked/on` names. DIR is any folder, preferably under `made/trees/`.

## Commands

```
checked/start.sh DIR FILE.hs NAME...               # Core of the NAMEs and all they call, linked, in an AnTT project DIR/antt; says which functions need a file
python3 checked/skeleton.py DIR NAME [turns]       # writes DIR/antt/src/EqNAME.antt, with holes `?..` where you write, and computes its clauses
python3 checked/clause.py DIR EqNAME [again]       # computes each clause that is still `?clause`, imports missing names, checks; `again`: all clauses anew
checked/check.sh DIR EqNAME                        # checks a file, holes shown; `all`: the whole tree without the cache, holes refused
checked/compare.sh DIR FILE.hs NAME INPUTS         # GHC on the prototype and `antt nf` on the plain function, on the same inputs
checked/take.sh DIR EqNAME FILE 'NAME [turns]'     # writes to FILE what you wrote: the hand file
checked/put.sh DIR HANDS                           # makes every Eq file of DIR from the hand files in the folder HANDS and fresh prints
```

After a change of FILE.hs, of GHC or of the kit, run `start.sh`, then `put.sh`; no Eq file is kept. `DIR/build/MODULE.dump-ds` is the Core.

## What you keep: the hand file

An Eq file is printed text with your text inserted, and it is regenerated each time. What is kept is `checked/proofs/TREE/NAME.antt`, which has only your text. Examples: `proofs/walk/walk.antt`, `proofs/tree/insert.antt`. Either write it directly, or work in the Eq file and let `take.sh` write it.

- The first line is `-- by hand: NAME`, followed by the words that were given to `skeleton.py`: `turns`, `partial`, `chars`, `open`, `unbounded`. A file without such a line is a module that you wrote, and is copied unchanged (`proofs/symbols/`).
- Write `use` lines only for names that your text needs and the printed file does not import. Then come paragraphs, separated by blank lines, in the order of the Eq file.
- **A declaration that the printed file has** is written without its signature: its clauses replace the printed ones. A line `unfolding a b` above them adds names to the printed line. Write a signature only where it differs from the printed one.
- **A new declaration of yours** is written in full. It is placed before the first of the declarations that follow it in your file, or else at the end.
- **A loop** is `mod WORD (x : T) .. where`, with its declarations indented by two. WORD is NAME, `_` and the name of the loop in the Haskell; `x` stands for its free variables. If the loop or `x` is later renamed in the Haskell, the words of your file stay: the printed file adopts them, and `put.sh` prints a `note:`. The free variables are matched by their types, and by their order where several fit.
- **A function that is passed on** gets a name that you choose, and is identified by its plain function: `mod added_plus where` with `added_plus x1 x2 = x1 +ℤ x2`, exactly as in the clause. It needs a name only if your text refers to it. In the Eq file that `skeleton.py` prints it is `NAME_argN`; give `NAME_argN=WORD` to `take.sh`, so that your file has no number.
- **A changed code of an argument:** `WORD_type = later (to (box int)) ⇒ _ ⇒ _ ⇒ _`, with `_` for each code that stays the same, including that of the result. The signatures are then printed with it. For `take.sh`, change the line in the Eq file and leave the signatures as they are.
- **A function whose name is a word of AnTT or of the kit,** such as `both` or `ends`, is printed as `both_`, so write it that way in your file too: `both_ x = ..`, `both_-is`, `both__size`; the first line keeps `both`. `put.sh` reports this.
- Use no name with a number from GHC, such as `$dEq_28`, and no position in the Core: these belong in the printed file.

`put.sh` stops with `STOP:` if the printed file has no place for some names, and lists them with the names that the printed file has. It also stops if AnTT refuses the file. `DIR/out/EqNAME.print` is the printed file, and `DIR/out/EqNAME.put` has the messages.

To keep a proof, put the hand files into `checked/proofs/TREE/`, a line `TREE MODULE NAME..` into `checked/proofs.list`, and the Haskell into `checked/programs/`. Then run `./make.sh trees` and `checked/prove.sh TREE`.

`prove.sh` requires a **case** for each NAME: values at which all premises of its theorem hold at once, with thunks for them. It builds one from the simplest values: 0, `[]`, and a constant function. If AnTT refuses `CaseNAME.antt`, the theorem says nothing at these values, since `ok` is false or a `partial` function has no value: write values in Haskell into `checked/cases.list`, as `TREE NAME VALUE..`. If there are none, the theorem says nothing. If you cannot tell, write `TREE NAME NO CASE: REASON` there: `prove.sh` prints it and counts the tree separately, not among the proved ones.

A handwritten theorem that is the purpose of the tree, such as `sums-final`, comes after a `#` in the line, `# MODULE.THEOREM MODULE.CASE`. Its case is a use of it, as in `proofs/sums/SumsCase.antt`; `checked/prove.sh accept TREE` records its statement once you have read it. If its premises are claims about other functions that the tree does not prove, write `conditional` instead of the case: the tree then does not count as proved. Currently `symbols` is the only such tree.

## Steps

1. `start.sh`. It prints the data types with their names in AnTT, and the functions that need a file, callees first. It exits with 0 even if functions are refused: look for `REFUSED` in the list. The list includes functions that only a dictionary refers to and that no clause reaches; a function needs a file from you only if a clause names it.
2. For each of them, callees first, write a hand file with only its first line, `-- by hand: NAME`, next to the finished ones, and run `put.sh` over the folder: it deletes the Eq file of each function that has no hand file there. It stops at this function, and the Eq file has the clause. `skeleton.py` also prints a single function, but only `put.sh` adds the files of `library/`. A callee whose `Eq` file exists gets an entry in the table. If a loop does not recurse on a part of an argument, add `turns`.
3. Read the clause, the right side of `NAME-is`: what the Core does on unknown arguments, where `G` is the function.
4. Write the parts listed under WRITE:
   - **the plain function**, total. Compare it with GHC by `compare.sh` before you prove anything. For a type variable the inputs have a `Natural`, with its `Eq`, `Ord` or `Num`. For an argument that is a function, give a name that the inputs define for both sides, `haskell half = ..` and `antt half = ..`: `inputs/times`, `inputs/all_`.
   - **`size`**, a number that decreases with each recursive call.
   - **`ok`**, the condition on the arguments under which the theorem holds; `true` unless the clause has a `throws` that the guards before it do not rule out. After changing it run `clause.py .. again`: it is part of the clauses of every caller.
   - **`solves`**: by clauses on the argument that the clause pattern-matches on, `NAME-is G .. ∙ ..`. State each call as a typed `let`: `let call : G .. ≡ gives (f ..) = calls (.., tt) omega grind in .. rw call grind`. If the proof needs the result of a test, use `either` of `Cases.antt`. See `proofs/ride/ride.antt`.
   After an edit run `clause.py DIR EqNAME`: it imports missing names and checks. Functions called by `ok` or `size` have to be `unfoldable pub`.
5. `checked/check.sh DIR all` exits 0. In `DIR/antt`, `antt report --no-cache src` (the binary is `antt-target/release/antt` in the kit, or `ANTT`) has the verdict `accepted` and nothing in `"assumed"` under `"trust"` (`"clean": false` only says that native arithmetic is on); `checked/assumed.py` reads it. For a tree made by `make.sh`, as described at the end of *What you keep*, `checked/prove.sh TREE` does all this and also runs the second kernel.

`grind` does most of the proof if the `unfolding` line has the plain function, `on fine fits fits_with`, and for bounds `fits_int`; with data types also `level level_at fits_all`.

## Loops by turns

For a loop that iterates until something is found. Example: `programs/Walk.hs`, `proofs/walk/`. You write one turn as a plain function: `done r`, `again args`, or `then_ args λ r. ..` where something is done with the result of the call; a turn has at most one recursive call.

- **`limit`**: how many turns are enough. **`stop`**: any value.
- **`ok`**, if termination depends on a path of places: `short next n place`, with `next : A → Option A`, `none` at the end.
- **`follows`** (you add it): `next` of the old place is the new one.
- **`enough`**: `along-path turn place next follows n xs grind`; or `ends-by` with a number that decreases.
- **`keeps`**: the conditions hold again for the next arguments: `short-next` for `ok`, then `grind`.
- **`turned`**: the clause equals the turn; mostly `grind`.
- **The caller** shows that its path is short: `short-by next measure n low falls`. The number is below n from the second place on, and decreases from there.
- **Facts about results**: `loop-gives turn stop P Q each n s enough p`, where `each` says what one turn does with P: `after-cond` splits it at the test. `enough` is your lemma, so `stop` does not have to satisfy anything.

A loop that terminates because each step leaves less of its input, such as `many`, needs no turns: its plain function is `repeated step n xs`, at most n steps, with n greater than the length of the input, and its `size` is that length. `ok` is `shortens step n xs`: a step that succeeds leaves less than it was given, at the places that the loop reaches and not necessarily at every input. A caller with a known step proves this by induction, and its theorem has no such premise. Example: `programs/Steps.hs`, `proofs/steps/many.antt`, `everything.antt`.

## Recursive and mutually recursive types

- Types that contain each other are printed as one group, each with a separate relation and a separate count `.._nodes`. All must have the same type variables in the same order. Examples: `programs/Group.hs`, `programs/GroupOf.hs`.
- If AnTT already has the types, declare this in a file next to the program: `FILE.kinds`, with a line `TYPE MODULE [CONSTRUCTOR=NAME ..]` for each, as in `machine/Machine.kinds`. Then the plain function may be an existing function, and `solves` is one clause for each constructor. Read the list `.. in AnTT:` that `start.sh` prints: it shows which constructor corresponds to which.
- For a function with a type variable, `Vars` is the first argument of the counts: `decls_nodes Vars x`.
- `start.sh` prints for each a count `.._nodes`: use it as `size` and name it in the `unfolding` line; `calls .. omega refl` then gives each part.
- AnTT does not support a type inside a list of itself. A list, `Maybe` or pair that contains the type gets a copy, such as `ExprList` for `[Expr]`, with `of_exprList` to convert it to the list. Write the plain function by `mutual` recursion on the type and the copy.
- If a callee such as `map` is given the function being defined, print the callee with `skeleton.py DIR map partial` first, and prove by recursion on the copy that all its calls together give the plain list. See `proofs/eval/`.
- Do the same for `traverse`, `mapM` or a `foldr` that you wrote: copy `proofs/walked/foldr.antt`, which is `foldr` with `partial`. Every use of `foldr` in the program then gives an outcome, even if its function has a value, as in `foldr (λ x y. gives (x + y)) 0 ns`: prove by induction that it is `gives` of a plain value. If the clause is too long to show, write it by hand, using the constructors, as in `proofs/walked/total.antt`.
- If you wrote the callee that is given the function being defined, as in `times k thinned x`, print it with `partial` too. The induction then covers the function at smaller arguments only, so prove that the callee applies it to no others: `near` in `proofs/handed/thinned.antt`.

## Characters and strings

- In AnTT a `Char` is a number, `ℕ`, and a `String` is `List ℕ`: `'z'` is 122. The relation says that the number is at most 0x10FFFF, so a character in the result of a function is within that bound. Examples: `programs/Letters.hs`, `proofs/letters/`.
- `==`, `<`, `isAsciiUpper` and similar tests become `eqb`, `ltb`, `leb`. `isDigit` becomes one comparison of words: `rw (digit-test c grind) ..` of `Chars.antt` turns it into `is_digit`.
- A function that calculates with the number of a character, as `isDigit` and `ord` do, needs the bound of its arguments: add the word `chars` (`-- by hand: digits chars`), and `good` includes it, with `unfolding fine fits fits_with`. Without the word, `good` says nothing about characters.
- The table of Unicode is cut, so `isAlpha`, `isUpper`, `isLower`, `isAlphaNum`, `isPrint` and `isControl` throw at every character, and `isSpace` throws above the character 0x377. `isAsciiUpper`, `isAsciiLower` and `isDigit` do not read the table.

## Operations on bits, and wide numbers

- `Word16`, `Word32`, `Word64` and `Word` are numbers in AnTT, like `Word8`, and `good` has their bounds; `Int64` is treated like `Int`. `Int8`, `Int16` and `Int32` have no code. Examples: `programs/Bits.hs`, `proofs/bits/`.
- A clause uses `bit_and`, `bit_or`, `bit_xor` of AnTT, and writes a shift as `x / 16` or `x * 16 % 256`, or as `x / 2 ^ i` if the distance is unknown. Its literals are computed.
- A mask is a remainder: `rw (bit_and-two-pow-sub-one 5 x) ..` turns `bit_and x 31` into `x % 32`. Parts without a common bit add up: `mul-two-pow-bit_or 8 a b low : bit_or (a * 256) b ≡ a * 256 + b`, with `low : b < 256`. The bounds of results: `bit_or-lt-two-pow 8`, `bit_xor-lt-two-pow 64`. The printed file imports these if a program needs them; the others are in `native.Bits`.
- `popCount`, `countLeadingZeros` and `countTrailingZeros` are computed by testing each bit, so a clause has up to 64 tests; no theorem about one of them has been proved yet.
- `fromIntegral` leaves `word_of (wrap_int ..)`: `word_of-twice x low` and `word_of-same x low` of `Bits.antt` remove it. For an unknown distance the clause has a test `eqb (2 ^ i) 0`: `power-test i`.
- **An unchecked shift by at least the width, or by less than 0, is an exception,** since GHC does not specify its result: `ok` has to exclude it. For a distance of at least the width, `shiftL` and `shiftR` have the same result as in GHC: 0, or -1 for `shiftR` of a negative number; a negative distance is an exception in GHC too.

## Type classes

- A dictionary is an ordinary argument: a tuple of the superclasses and the methods of the class, each a plain function. In a function with `Eq a` the first argument `d` has `==` as `d.0` and `/=` as `d.1`. A theorem holds for every dictionary whose methods have these plain functions. Examples: `library/lookup.antt`, `programs/Keys.hs`, `proofs/keys/`.
- **A hand file with only its first line** takes the clause as the plain function, if every path through it ends in a value. The theorem then says what the Core does, in the terms of AnTT, and a mistake in the program is on both sides of it; `prove.sh` reports this for such a NAME. Let a caller specify what it should be, as `sevens` does for `sevenFirst` in `proofs/steps/`.
- An instance gets a file without any handwritten line if its clause has a value. The file is named after the instance, or after the class and the type: `eqChar_dict`, `eqCard_dict`, `eq_list_char_dict`. **It is generated from the Core, so it says what the instance does and not what it should do.** To state an instance yourself, write a hand file for it, `-- by hand: z`$fPricedCard open`, like `proofs/keys/pricedCard.antt`. `put.sh` prints a `note:` for each instance of the program that has not been stated by hand.
- A method that calls itself has a hand file named after the instance and the method, `-- by hand: Classes`$fEqList.==`; its words begin with `eqList_eq`.
- A method with an additional type variable, such as `fmap`, has no code: no theorem says anything about it.
- **A method of `Num`, `Integral`, `Enum` and similar classes may throw,** such as `-` of `Natural` below 0, so it gives an `Outcome` in every instance. Print a function over any `Num` with `partial`: its plain function gives an outcome too, `total d (x ∷ xs) = on (total d xs) λ r. d.0 x r`, and where that is `throws` its theorem says nothing. A caller at a known instance has a value: it either proves by induction that the outcome is `gives` of its plain function, or has an `ok`. Examples: `programs/Numbers.hs`, `proofs/numbers/totalInt.antt`, `lessNatural.antt`.
- `Ord`: `d.0` is `Eq`, then `compare`, `<`, `<=`, `>`, `>=`, `max`, `min`, `d.1` to `d.7`. For a known instance write the name of the dictionary, `ord_list_int_dict.1 x y`. Examples: `programs/Order.hs`, `proofs/order/`; `ordCard.antt` states an instance.
- To show that an instance satisfies its class, prove a function without an argument that uses it, such as `closedBest`: its theorem has no premise.
- A class over a type constructor is refused as a constraint of a function that gets a file. Where a method is taken out of a known instance, such as `elem` of `Foldable` at lists, the run continues into it.
- A clause that is too long to show is written to `out/EqNAME.long` with every name unfolded. Then state `NAME-is` by hand, calling the callees by their names, and prove it by `sym refl`: `proofs/linker/meaningIn.antt`.

## Loops of GHC's library

- These are proved in `library/`, for any types and without any lines from you: `++`, `map`, `foldr`, `length`, `filter`, `break`, `dropWhile`, `zip`, `reverse`, `elem`, `lookup`, `isPrefixOf`, `stripPrefix`, `==` and `compare` on lists, `take` (its loop `unsafeTake`), `drop`, `splitAt`, `takeWhile`, `zipWith`, `init`, `[m .. n]` of `Int` and `==` against a string literal. The printed file has an entry for each caller at the types at which it uses them, and `put.sh` adds their files. `library/append.antt` has the word `open`, so a clause has `xs ++ ys` for it. `init` requires a nonempty list: the `ok` of a caller has to say so if its own tests do not ensure it. Examples: `programs/Twice.hs`, `proofs/twice/`; `programs/Lists.hs`, `proofs/lists/`; `programs/Usual.hs`, `proofs/usual/`, where `foldr` and `length` are reached through `Foldable`.
- To add another loop, write its hand file, `-- by hand: List`reverse`, without any type in it, and it is handled in the same way. A file that is useful for every program belongs in `library/`, and one with a class constraint has to be there: only then are the types of its dictionaries among those of the program.
- A loop may be reached through a method of a known instance, as `foldr` is by `and`, `concat` and `sequence`, and a function that such a method passes on gets an entry too, as `NAME_argN`. Your text may have to name it: read the clause. Example: `programs/Folds.hs`, `proofs/folds/`.
- If a loop is used at two types, the names for the second type have a 2: `lenAcc xs n` and `lenAcc2 ys n`. The run uses the entry whose type fits the arguments. If it uses the wrong one, the clause has `unfinished`: move one of the uses into a separate function with a signature.
- To unfold `foldr` at known types, write `unfolding foldr Deep.EqFoldrOf.foldr_go`.
- `foldl'`, `sum` and `product` become a `foldr` over functions, `foldr (f_arg3 f_arg1) f_arg2 xs z`, with one entry for your step, one for that of `foldl'` and one for `id`. `from-left` of `Lefts.antt` turns it into `foldl f_arg1 z xs`; both of its equations are `refl` if `foldr Deep.EqFoldrOf.foldr_go` and the entries for `foldl'` and `id` are unfolded. Then prove by induction, over any accumulator, what the fold is. Examples: `programs/Lefts.hs`, `proofs/lefts/`. The accumulator must have a known type: at a type variable the clause has `unfinished`, since nothing says that such a value is ever evaluated.
- `infer.py` may guess the types at which a loop is used, from the number of fields of a constructor. If the guess is wrong, AnTT refuses the file.
- If the clause of a function that is passed on consists of tests that all end in a value, its plain function is generated, for example `cond x1 false true`.

## Functions as arguments

- An argument that is a function has the code `pure`: it has a value at each argument, and is a plain AnTT function. The caller has to prove this. A lambda has a section `NAME_argN` in the caller's file, with its plain function filled in. For a callee that is given fewer arguments than it takes, the table has `NAME-early`, and `ok` then covers only these first arguments: `NAME_early_ok`. A method counts as such a callee, since its instance names it without arguments. If its `ok` has to cover all arguments, write `NAME_ok` in the hand file: then there is no `NAME-early`, and a caller has an entry for it where it gives all arguments (`proofs/steps/many.antt`).
- If it may throw, print with `partial`: the plain function then gives an `Outcome`, in its signature and in `F`.

## Strict fields

A constructor evaluates its strict fields, so if a field throws, the clause has `throws`, whether or not the field is ever used: `share` in `programs/Strict.hs`, whose `ok` requires that the divisor is not 0. The arguments of a theorem have values, so it says nothing about an argument that throws, unless the code of the argument is `later ..`. A strict field whose type is a type variable, and which the function fills, gives `unfinished`: nothing says that a value of such a type is ever evaluated.

## The plain function

- It calls the plain function of a callee.
- An argument that may stay unevaluated and may fail there is `later (to ..)`; one that cannot keeps its plain code. To change an argument, write it in `NAME_type`, give it `Outcome` in the signatures of `NAME`, `NAME-is` and `NAME-machine`, then run `clause.py .. again`.
- **`Integer`** if the prototype subtracts: nothing more to do. **`Natural`** for counts: a subtraction leaves `cond (ltb n 1) throws ..`, which the guard before it rules out; otherwise its test goes into `ok`; if the guard is `n == 0`, `count-down` of `Cases.antt` removes both at `suc n`. **`Int`** for its bounds: the clause has `wrap_int (x +ℤ y)`, and `wrap_int-same _ grind` removes it where the sum fits; or unfold `wrap_int` and let `grind` work out what an overflow does.
- With `Int` or `Word8`, `good` has the bounds of the arguments, and each recursive call must prove them again. If nothing is known about a list of bytes that was returned by a function argument, and the function calculates with none of them, add the word `unbounded`: `good` then has no bounds, and the theorem is the same (`proofs/rests/times.antt`). The bound of a free variable of a loop is `x-in`.
- Each local loop has a section above the function; what is free in the loop is a variable there.
- A callee with type variables that is used at one closed type is treated as having that type; for any other, the entry is printed at the types of its uses, see *Loops of GHC's library*. Only an entry of a different form is written by hand, as in `proofs/total/total.antt` for a `foldr` whose function may have no value.

## What refusals mean

| Message | Usual meaning |
|---|---|
| "the run is too long to show" | a loop over an unknown list or number has no entry: prove that callee or loop first; or the function has many cases: state `NAME-is` yourself with the plain function on the right and prove it by cases, as in `proofs/machine/compute.antt` |
| `unfinished` in a clause | a wrong code, or a loop or lambda without an entry: read the notes of `skeleton.py`. In two places the word is right. `cond (ltb e 256) (gives e) unfinished` only tests whether a word is in range: prove it, mostly by `grind`. And a strict field that is filled by a test, such as `width >= 1`, becomes `elim (.. .make 0 xs) [ \| none ↦ unfinished \| some x ↦ gives x ]`, whose first case does not happen |
| `throws` in a clause | an exception in the Core, or the `ok` of a callee: find what refutes it, or else put it into `ok` |
| "refused" at `start.sh` | the plugin or the kit does not support it, such as a class over a type constructor: report it |
| `call .. F` left in the goal | the `unfolding` line lacks a plain function |
| `/` or `%` of integers | `grind integers` |
| `NoProofFound` | read what it advises: usually a name for the `unfolding` line |

Not covered: types that contain themselves at other arguments, inside a function or under another data type of the program; strict fields filled at a type variable; class constraints over type constructors; mutually recursive functions or loops; and a function that is passed as an argument and calls the function around it, unless its callee is `partial`.

## The theorem

`NAME-machine`, which is printed for you, says: for any arguments, each with a thunk that the machine evaluates to it, and with `ok` true, the machine on the Core reaches the value of the plain function.

## A whole prototype

For `prototype :: [Word8] -> ([Word8], Word8)`, `tree/Final.antt` has the last step: from `prototype-right` with an `ok` that is always `true`, and from what `main` of the Rattle program ensures, it derives that the output and the exit status of the program are those of GHC's Core on the input that the program read. Example: `programs/Sums.hs`, `proofs/sums/`; copy `SumsFinal.antt` and change the names. The half about the Rattle program is left as parameters. `right-input` and `wrong-input` there show the theorem at one input each.
