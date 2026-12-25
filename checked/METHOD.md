# From a Haskell function to a theorem about the machine

This page says how to get AnTT to accept that GHC's Core of a total Haskell function, run on a small trusted machine, evaluates to the value of your plain AnTT function. First read `skills/antt/SKILL.md` of the Rattle repository. Run all commands from the top of this repository. Files named without `checked/` in front, such as `programs/Walk.hs`, `proofs/walk/`, `library/append.antt` or `machine/Machine.kinds`, are in `checked/`, and `Cases.antt` and similar files are in `checked/tree/`. `make.sh` has to have run once, and everything runs on the CPUs that `checked/on` names. DIR is any folder, preferably under `$MADE/trees/`, with `MADE` set as in the README.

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

An Eq file is printed text with your text inserted, and it is regenerated each time. What is kept is `checked/proofs/TREE/NAME.antt`, which has only your text. Examples: `proofs/walk/walk.antt`, `proofs/tree/insert.antt`. Either write it, and `put.sh` makes the Eq file; or print the Eq file with `skeleton.py`, work in it, and let `take.sh` write the hand file. If `put.sh` made the Eq file, `take.sh` has no printed file to compare it with. EqNAME is `EqMyFunction` for `myFunction`; both scripts print the name.

- The first line is `-- by hand: NAME`, followed by the words that were given to `skeleton.py`: `turns`, `rounds`, `partial`, `chars`, `open`, `unbounded`. A file without such a line is a module that you wrote, and is copied unchanged (`proofs/symbols/`).
- Write `use` lines only for names that your text needs and the printed file does not import. Then come paragraphs, separated by blank lines, in the order of the Eq file.
- **A declaration that the printed file has** is written without its signature: its clauses replace the printed ones. A line `unfolding a b` above them adds names to the printed line. Write a signature only where it differs from the printed one.
- **A new declaration of yours** is written in full. It is placed before the first of the declarations that follow it in your file, or else at the end.
- **A loop** is `mod WORD (x : T) .. where`, with its declarations indented by two. WORD is NAME, `_` and the name of the loop in the Haskell; `x` stands for its free variables. If the loop or `x` is later renamed in the Haskell, the words of your file stay: the printed file adopts them, and `put.sh` prints a `note:`. The free variables are matched by their types, and by their order where several fit.
- **A function that is passed on** gets a name that you choose, and is identified by its plain function: `mod added_plus where` with `added_plus x1 x2 = x1 +ℤ x2`, exactly as in the clause. It needs a name only if your text refers to it. In the Eq file that `skeleton.py` prints it is `NAME_argN`; give `NAME_argN=WORD` to `take.sh`, so that your file has no number.
- **A changed code of an argument.** A *code* says what type an argument or a result has, and whether it may have no value; `tree/Types.antt` has all codes. Write `WORD_type = later (to (box int)) ⇒ _ ⇒ _ ⇒ _`, with `_` for each code that stays the same, including that of the result. The signatures are then printed with it. For `take.sh`, change the line in the Eq file and leave the signatures as they are.
- **A function whose name is a word of AnTT or of the kit,** such as `both` or `ends`, is printed as `both_`, so write it that way in your file too: `both_ x = ..`, `both_-is`, `both__size`; the first line keeps `both`. `put.sh` reports this.
- Use no name with a number from GHC, such as `$dEq_28`, and no position in the Core: these belong in the printed file.

`put.sh` stops with `STOP:` if the printed file has no place for some names, and lists them with the names that the printed file has. It also stops if AnTT refuses the file. `DIR/out/EqNAME.print` is the printed file, and `DIR/out/EqNAME.put` has the messages.

To keep a proof, put the hand files into `checked/proofs/TREE/`, a line `TREE MODULE NAME..` into `checked/proofs.list`, and the Haskell into `checked/programs/`. Then run `./make.sh trees` and `checked/prove.sh TREE`.

`prove.sh` requires a **case** for each NAME: values at which all premises of its theorem hold at once, with thunks for them. It builds one from the simplest values: 0, `[]`, and a constant function. If AnTT refuses `CaseNAME.antt`, the theorem says nothing at these values, since `ok` is false or a `partial` function has no value: write values in Haskell into `checked/cases.list`, as `TREE NAME VALUE..`. If there are none, the theorem says nothing. If you cannot tell, write `TREE NAME NO CASE: REASON` there: `prove.sh` prints it and counts the tree separately, not among the proved ones.

A handwritten theorem that is the purpose of the tree, such as `sums-final`, comes after a `#` in the line, `# MODULE.THEOREM MODULE.CASE`. Its case is a use of it, as in `proofs/sums/SumsCase.antt`; `checked/prove.sh accept TREE` records its statement once you have read it. If its premises are claims about other functions that the tree does not prove, write `conditional` instead of the case: the tree then does not count as proved. Currently `symbols` is the only such tree.

## Steps

1. `start.sh`. It prints the data types with their names in AnTT, and the functions that need a file, callees first. It exits with 0 even if functions are refused: look for `REFUSED` in the list. The list includes functions that only a dictionary refers to and that no clause reaches; a function needs a file from you only if a clause names it.
2. For each of them, callees first, write a hand file with only its first line, `-- by hand: NAME`, next to the finished ones, and run `put.sh` over the folder. It rebuilds the Eq files of all hand files; the Eq file then has the clause, and a line on the screen, `EqNAME: exit 0, holes: ..`, names what is left to write. `skeleton.py` also prints a single function, but only `put.sh` adds the files of `library/`. A callee whose `Eq` file exists gets an *entry* in the table of the caller: its call stays a call in the clause. The Core of any other callee is run, so that its code becomes part of the clause. If a loop does not recurse on a part of an argument, add `turns`.
3. Read the clause, the right side of `NAME-is`: what the Core does on unknown arguments, where `G` is the function.
4. Write the parts listed under WRITE:
   - **the plain function**, total. Compare it with GHC by `compare.sh` before you prove anything. For a type variable the inputs have a `Natural`, with its `Eq`, `Ord` or `Num`. For an argument that is a function, give a name that the inputs define for both sides, `haskell half = ..` and `antt half = ..`: `inputs/times`, `inputs/all_`.
   - **`size`**, a number that decreases with each recursive call.
   - **`ok`**, the condition on the arguments under which the theorem holds; `true` unless the clause has a `throws` that the guards before it do not rule out. After changing it run `clause.py .. again`: it is part of the clauses of every caller.
   - **`solves`**: by clauses on the argument that the clause pattern-matches on, `NAME-is G .. ∙ ..`. State each call as a typed `let`: `let call : G .. ≡ gives (f ..) = calls (.., tt) omega grind in .. rw call grind`. If the proof needs the result of a test, use `either` of `Cases.antt`. See `proofs/ride/ride.antt`.
   After an edit of the hand file run `put.sh`; after an edit of the Eq file run `clause.py DIR EqNAME`: it imports missing names and checks. Functions called by `ok` or `size` have to be `unfoldable pub`.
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

## Loops without a known bound

A loop over any `Integral` may not terminate: that depends on the instance. For such a function the word is `rounds`, instead of `turns` or a `size`. Examples: `library/gcd.antt`, `library/powImpl.antt`; a caller at a known instance: `proofs/powers/shared.antt`, `power.antt`.

- **`NAME_upto n`**: the result of at most n rounds, as an outcome: `throws` for 0, and for `suc n` the clause with `NAME_upto n` instead of `G`. `NAME-more` is then just `NAME-is (NAME_upto n) ..`. AnTT proves by induction on n that each `NAME_upto n` is right (`Rounds.antt`); nothing has to decrease, and there is no `ok`.
- **`NAME_rounds`**: how many rounds to make for these arguments, any number: `NAME` is `NAME_upto` of that number. If there are too few, `NAME` is `throws` and its theorem says nothing. So a caller at a known instance proves that they are enough, by an induction in which `NAME_upto k` is `gives` of a separate plain function for `NAME` at this instance.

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
- `Integral`: `d.0` is `Real`, which has `Num` as `d.0.0`, `Ord` as `d.0.1` and therefore `Eq` as `d.0.1.0`; `d.1` is `Enum`, `d.2` to `d.8` are `quot`, `rem`, `div`, `mod`, `quotRem`, `divMod`, `toInteger`. For `Integer` and `Natural`, `enumFrom` and `enumFromThen` give infinite lists, so they are `throws` in the dictionary, and no theorem says anything about these lists. The only exception is a descending `enumFromThen` of `Natural`, which gives a finite list and has a value.
- `Ord`: `d.0` is `Eq`, then `compare`, `<`, `<=`, `>`, `>=`, `max`, `min`, `d.1` to `d.7`. For a known instance write the name of the dictionary, `ord_list_int_dict.1 x y`. Examples: `programs/Order.hs`, `proofs/order/`; `ordCard.antt` states an instance.
- To show that an instance satisfies its class, prove a function without an argument that uses it, such as `closedBest`: its theorem has no premise.
- A class over a type constructor is refused as a constraint of a function that gets a file. Where a method is taken out of a known instance, such as `elem` of `Foldable` at lists, the run continues into it.
- A clause that is too long to show is written to `out/EqNAME.long` with every name unfolded. Then state `NAME-is` by hand, calling the callees by their names, and prove it by `sym refl`: `proofs/linker/meaningIn.antt`.

## Loops of GHC's library

- These have hand files in `library/`: `++`, `map`, `foldr`, `length`, `filter`, `break`, `dropWhile`, `zip`, `reverse`, `elem`, `lookup`, `isPrefixOf`, `stripPrefix`, `==` and `compare` on lists, `take` (its loop `unsafeTake`), `drop`, `splitAt`, `takeWhile`, `zipWith`, `init`, `span`, `lines`, `unlines`, `unzip`, `transpose`, `nub`, `nubBy` and its loop `elem_by`, `foldr1`, `intersperse`, `intercalate`, `unwords`, `mapMaybe`, `scanl`, `[m .. n]` and `[a, b .. c]` of `Int`, `show` of `Int`, `Integer`, `Natural` and of lists, but not of a `String`, whose loop ``Show`showLitString`` has no file, `gcd` and `^` over any `Integral`, `[a, b .. c]` of `Integer` and `Natural`, and `==` against a string literal. The files name no type, and AnTT proves them again at the types of each program, without any lines from you. The printed file has an entry for each caller at the types at which it uses them, and `put.sh` adds their files. `library/append.antt` has the word `open`, so a clause has `xs ++ ys` for it. `init` requires a nonempty list: the `ok` of a caller has to say so if its own tests do not ensure it. `[a, b .. c]` requires that the list is finite, so it excludes `a == b` with `a <= c`: see `proofs/ranges/stepped.antt`. `foldr1` gives an outcome, since a type variable has no value for the empty list: a caller proves that it is `gives` of a plain function, see `proofs/ranges/joinedBy.antt`. `gcd` and `^` give an outcome too: a caller proves that their rounds are enough, see *Loops that nobody can bound beforehand*. Examples: `programs/Twice.hs`, `proofs/twice/`; `programs/Lists.hs`, `proofs/lists/`; `programs/Shown.hs`, `proofs/shown/`; `programs/Ranges.hs`, `proofs/ranges/`; `programs/Plan.hs`, `proofs/plan/`; `programs/Usual.hs`, `proofs/usual/`, where `foldr` and `length` are reached through `Foldable`.
- To add another loop, write its hand file, `-- by hand: List`reverse`, without any type in it, and it is handled in the same way. A file that is useful for every program belongs in `library/`, and one with a class constraint has to be there: only then are the types of its dictionaries among those of the program.
- A loop may be reached through a method of a known instance, as `foldr` is by `and`, `concat` and `sequence`, and a function that such a method passes on gets an entry too, as `NAME_argN`. Your text may have to name it: read the clause. Example: `programs/Folds.hs`, `proofs/folds/`.
- If a loop is used at two types, the names for the second type have a 2: `lenAcc xs n` and `lenAcc2 ys n`. The run uses the entry whose type fits the arguments. If it uses the wrong one, the clause has `unfinished`: move one of the uses into a separate function with a signature.
- To unfold `foldr` at known types, write `unfolding foldr Deep.EqFoldrOf.foldr_go`.
- `foldl'`, `sum` and `product` become a `foldr` over functions, `foldr (f_arg3 f_arg1) f_arg2 xs z`, with one entry for your step, one for that of `foldl'` and one for `id`. `from-left` of `Lefts.antt` turns it into `foldl f_arg1 z xs`; both of its equations are `refl` if `foldr Deep.EqFoldrOf.foldr_go` and the entries for `foldl'` and `id` are unfolded. Then prove by induction, over any accumulator, what the fold is. Examples: `programs/Lefts.hs`, `proofs/lefts/`. The accumulator must have a known type: at a type variable the clause has `unfinished`, since nothing says that such a value is ever evaluated.
- `infer.py` may guess the types at which a loop is used, from the number of fields of a constructor. If the guess is wrong, AnTT refuses the file.
- If the clause of a function that is passed on consists of tests that all end in a value, its plain function is generated, for example `cond x1 false true`. If it calls a function that gives an outcome, as in `map (gcd 6) ns`, its plain function stays a hole: write it and the proof `NAME_arg1-same`, see `proofs/powers/sharedWith6.antt`.

## Functions as arguments

- An argument that is a function has the code `pure`: it has a value at each argument, and is a plain AnTT function. The caller has to prove this. A lambda has a section `NAME_argN` in the caller's file, with its plain function filled in. For a callee that is given fewer arguments than it takes, the table has `NAME-early`, and `ok` then covers only these first arguments: `NAME_early_ok`. A method counts as such a callee, since its instance names it without arguments. If its `ok` has to cover all arguments, write `NAME_ok` in the hand file: then there is no `NAME-early`, and a caller has an entry for it where it gives all arguments (`proofs/steps/many.antt`).
- If it may throw, print with `partial`: the plain function then gives an `Outcome`, in its signature and in `F`.

## Strict fields

A constructor evaluates its strict fields, so if a field throws, the clause has `throws`, whether or not the field is ever used: `share` in `programs/Strict.hs`, whose `ok` requires that the divisor is not 0. The arguments of a theorem have values, so it says nothing about an argument that throws, unless the code of the argument is `later ..`. A strict field whose type is a type variable, and which the function fills, gives `unfinished`: nothing says that a value of such a type is ever evaluated.

## The plain function

- It calls the plain function of a callee.
- An argument that may stay unevaluated and may fail there is `later (to ..)`; one that cannot keeps its plain code. To change an argument, write it in `NAME_type`, give it `Outcome` in the signatures of `NAME`, `NAME-is` and `NAME-machine`, then run `clause.py .. again`.
- **`Integer`** if the prototype subtracts: nothing more to do. **`Natural`** for counts: a subtraction leaves `cond (ltb n 1) throws ..`, which the guard before it rules out; otherwise its test goes into `ok`; if the guard is `n == 0`, `count-down` of `Cases.antt` removes both at `suc n`. **`Int`** for its bounds: the clause has `wrap_int (x +ℤ y)`, and `wrap_int-same _ grind` removes it where the sum fits; or unfold `wrap_int` and let `grind` work out what an overflow does.
- With `Int` or `Word8`, `good` has the bounds of the arguments, and each recursive call must prove them again. If nothing is known about a list of bytes that was returned by a function argument, and the function calculates with none of them, add the word `unbounded`: `good` then has no bounds, not even in its loops, and the theorem is the same (`proofs/rests/times.antt`). The bound of a free variable of a loop is `x-in`.
- Each local loop has a section above the function; what is free in the loop is a variable there.
- A callee with type variables that is used at one closed type is treated as having that type; for any other, the entry is printed at the types of its uses, see *Loops of GHC's library*. Only an entry of a different form is written by hand, as in `proofs/total/total.antt` for a `foldr` whose function may have no value.

## What refusals mean

For a function that `put.sh` makes, `DIR/out/EqNAME.put` has all output of `skeleton.py` and `clause.py`.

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

## Properties

- **The words** are in `checked/properties/Say.hs`. A property gives a claim, `Say`, and a claim evaluates to `No`, `Unknown` or `Yes`. `is b` makes a claim from a `Bool`; `==>` is *if .. then*, `/\` is *and*. Properties with these three can be proved; the README shows an example and its theorem.
- **Who.** The properties of a new program are written before its code, by somebody who has seen none of it. This does not apply to a small function that exists only to test one part of the kit.
- **Where.** For `checked/programs/M.hs` write the file `checked/properties/MProps.hs`: `module MProps where`, with `import M` and `import Say`. If the name of the module of properties does not match that of the program, such as `BezoutProps.hs` for `Gcd.hs`, it needs a line in `properties/of.sh`. A property is a function `p_NAME :: A -> B -> Say` with a signature on one line; it is claimed for all arguments. Its helpers are functions of the same file. Example: `properties/OrderProps.hs`.
- **What.** Three or four that together nearly say what the function is for, such as *in order, and the same elements as often*. None repeats the code of the program. Write five or more wrong versions in `properties/wrong/M.txt`, each a line `NAME<tab>TEXT<tab>TEXT INSTEAD` (`properties/wrong.py`), or, for a program that is not in this repository, `NAME<tab>@LINE:WORD<tab>TEXT INSTEAD`, where WORD is one name, number, operator or bracket, so that none of its code is quoted. A wrong version that passes shows what the properties do not say.
- **How.** Make what a property is about an argument, and do not use `every`: it never evaluates to `Yes`, so a property that only says `every ..` is `silent`. A premise is `is .. ==> is ..`. Use only one in a property, so that it is clear which premise the count of tests refers to. If the premise is met too rarely (`idle`), build the argument from others, as `p_fewestLines` takes the lines and joins them into words. If a name of `Say` is also a name of the program, hide it.
- **Test.** `checked/properties.sh M`, then `checked/properties.sh wrong M`. Generators are derived from the types; a data type of the program has to be exported with its constructors. The first command prints one of these for each property: `passed`; `FAILED`, with the smallest arguments that it found; `idle`, if the premise is met too rarely; `silent`, if every claim evaluates to `Unknown`; or `no answer`, if a run is out of time or memory. Without a mark, only `passed` is as expected.
- **Prove.** A line `-- not proved: REASON` above a property keeps it out of the tree. For the others write a line `mprops ../properties/MProps` in `proofs.list`, and in `checked/proofs/mprops/` a hand file for each recursive helper, as for any function. A property needs a hand file only if its plain function cannot be generated from its clause, as for `p_lessNaturalBack` in `proofs/numbersprops/`: its clause has an exception after a test, which the proof rules out. `checked/properties/tree.sh $MADE/trees/mprops MProps` makes the tree, as often as you change the proof; `antt/src/Says.antt` there has what each property says, `p_NAME_says`. Prove `pub p_NAME-holds : (x : A) (y : B) → p_NAME_says x y` in `Holds.antt`. `Proved.antt` is then printed, with `p_NAME-cannot-fail`: the machine on the Core of the property reaches a verdict that is not `No`. When AnTT accepts it, run `./make.sh trees`: the commands under *What is proved* need a tree that `make.sh` has finished.
- **Any `Ord`.** `p_NAME-holds : (d : OrdOf (Vars 0)) → OrdLaws d → ..`, with the premise only if the proof needs it; the theorem then has it too. Its case must be an order that satisfies the laws, and the simplest values do not: write one into `cases.list`, like that for `p_largestThere`, whose functions are constant. `prove.sh` adds the proof of the laws and a use of `p_NAME-cannot-fail` at these values, and AnTT refuses them if a law fails. See `proofs/orderprops/Holds.antt` and `properties/tree/Laws.antt`, which also proves the laws for the natural numbers.
- **Bounds.** After an argument whose type has a bound (a word, `Int`, `Char`, also inside a list or a pair) `p_NAME-holds` takes an argument `fits CODE x ≡ true`, with the same code as in `p_NAME-machine`. See `proofs/bitsprops/Holds.antt`.
- **What is proved** is decided by AnTT, not by a name in a file: `checked/properties.sh M` checks whether AnTT accepts `Proved.antt` of the tree and what each theorem assumes, and `checked/prove.sh mprops` does the same without the cache and with both kernels, and requires a case for each property, as for any function. The tree must have been made from the current files.
- **A run that is out of time or memory** has *no answer*, neither passed nor failed. If a test just takes too long, write `tested`, with the condition under which to test, before the complete claim; a premise would make the claim weaker.
- **What fails stays,** with its reason in a mark. Above a property: `-- not proved: REASON`, `-- refuted: REASON`, `-- refuted, which no test shows: REASON`, `-- no answer: REASON`. In `wrong/M.txt` after a tab: `passes: REASON`, `no answer: REASON`. At the top of the module, for a function that `properties.sh others` changes: `-- free: FUNCTION: REASON`, for changes that no property has to refuse, and `-- no answer: FUNCTION: REASON`, if no change can be tried or some have no answer in time. Either of these two also excuses that not all changes were tried in time. A mark excuses only what it names, and none excuses a run that died. A failure without a mark counts as *not as expected*. When a claim is changed and the old one was not false, the old version stays as a test under a separate name, unless a wrong version shows that another property refuses everything that it refused. A program without properties has a line with the reason in `properties/without.list`, and a module of properties without wrong versions has one in `properties/wrong/without.list`.
- *Not yet supported* in a property that is to be proved: `\/`, `each`, `oneOf`, `every` and `some`.

## A whole prototype

For `prototype :: [Word8] -> ([Word8], Word8)`, `tree/Final.antt` has the last step: from `prototype-right` with an `ok` that is always `true`, and from what `main` of the Rattle program ensures, it derives that the output and the exit status of the program are those of GHC's Core on the input that the program read. Example: `programs/Sums.hs`, `proofs/sums/`; copy `SumsFinal.antt` and change the names. The half about the Rattle program is left as parameters. `right-input` and `wrong-input` there show the theorem at one input each.
