# How the text of a printed module looks

**This page is a record:** the author of the second printer was given it as it stands below. Two things are otherwise now:

- `containers` is printed too (C12).
- A string literal is an address: a function from a distance to the bytes from there on (C11).

[DECISIONS.md](DECISIONS.md) has these and the other conventions that came after this page.

## For whom this page is

For somebody who writes a printer of GHC's Core and has not seen ours. This page says how a thing is spelled, wherever several spellings would be right. It does not say when a form applies, nor which of GHC's things need care: that is what the second printer is for.

## What is printed, and what the text is for

A GHC plugin prints the Core of each module. The language of the text is the type `Expr` in `trusted/Core.antt`, and `trusted/Machine.antt` is the evaluator that gives it its meaning. The machine evaluates by name: an argument, a field and what a `bind` binds are evaluated when their value is asked for, and not before; `case` evaluates what it is given. **What the printed text does on the machine has to be what the Core does in GHC, by GHC's own rules for Core at `-O0`: the same value where GHC has one, and no value where GHC throws or does not end.** Which of two exceptions is thrown does not matter.

- The Core is the one that GHC shows with `-ddump-ds`: what comes out of the desugarer after GHC's simple optimiser, and before every other pass. GHC is 9.14.2.
- The plugin has one option, the folder to write to. The module `M` gives the file `FOLDER/M.core`.
- A linker joins the texts of the program's modules with the texts of GHC's own library, which the same plugin has printed module by module. A name means what the text of its module defines under it. A name that no text defines stops the linker.
- What has no meaning on the machine is refused and never printed as something else.

## The file

One line for each top-level binding, in the order in which GHC has them, the members of a recursive group one after the other: `NAME = EXPR`.

## Names

- A top-level binding of this module is `` `occ ``: a backquote and the occurrence name, as GHC has it, with nothing escaped, at its definition and wherever it is used in this module.
- If a spelling is taken already, the next binding with it is `` `occ_2 ``, then `` `occ_3 ``.
- A name of another module `M` is `` `M:occ ``. It has to be the binding that GHC means, whatever else exists. The modules of the program itself (GHC's unit `main`) and of the packages `ghc-internal`, `ghc-prim`, `ghc-bignum` and `transformers` are printed. For a module of any other package the name is `` `M@PACKAGE:occ ``, with the package's name without version and hash; no text defines such a name, so the linker stops there.
- GHC's primitive operations are names of their module like others.
- Local variables have no names, see `var` in `Core.antt`.

## Expressions

A constructor of `Expr`, `Defs` or `Alts` with arguments stands in parentheses, its parts separated by one space: `(app F A)`, `(lam E)`, `(bind A E)`, `(var 0)`, `(alt 1 E REST)`, `(alt_lit 5 E REST)`, `(other E REST)`, `(def A REST)`, `(letrec DEFS E)`. Without arguments there are no parentheses: `raise`, `no_alt`, `no_def`, `add`. The constructor `top` is not written: the name stands there.

- **Natural numbers** are decimal. Integers are `(pos 5)` for 5 and `(negsuc 4)` for -5, so `(negsuc 0)` is -1.
- **Whatever Core has only for types is not in the text:** types, coercions, casts, ticks, and the lambdas and arguments for types and coercions.
- **`let`** without recursion is `bind`; each recursive group is one `letrec`, also one with a single member.
- **Evaluation.** Where the text has to say that something is evaluated before the rest goes on, it says `(case A (other REST no_alt))`. From there on the value is the variable that the `case` binds, and what was bound before is not used for it any more. For an application this is `(case A (other (app F (var 0)) no_alt))`.
- **The alternatives** of a `case` stand in the order in which they have to be tried on the machine, otherwise in GHC's order. `other` ends no list by itself: `(other E no_alt)`.
- **A function that only gives back what it gets** is `(lam (var 0))`. **A constructor** is `(con K)`, counted from 0. If one has to do something with its arguments first, it is a function of all its arguments: as many `lam` as it has, then the evaluation from the first argument to the last, then `con` applied to all, each evaluated one by its new variable.
- **A constructor's wrapper** (`$WCon`) is no definition in any printed text: print what it does in its place.
- **A method of a class, or a superclass, taken out of a dictionary** is `(field I {- occ -})`, with `I` as in `Core.antt` and the occurrence name of the method or of the superclass selector in the comment.
- **What throws.** A call of a function that GHC itself knows and that only throws is `raise`, with what it is given left out. These are the primitive operation that throws, and the functions that the desugarer calls where a pattern, a guard, a method or a field is lacking. A function of the library that ends up throwing is a name like others.

## Literals

- `Int#` is `lit_int`; `Char#` is `lit` with the number of the character. For the other types see `Core.antt`. What the machine has no numbers for is refused: floating point, and the types with 8, 16 and 32 bits; `Int64#` also.
- **A string literal** (`Addr#`) is printed as the Haskell list of its bytes, each as a `Char`: `(app (app (con 1) (app (con 0) (lit 104))) REST)` for a cons, `(con 0)` for the end. The library's functions that make a list out of such a literal are then the identity, by a definition made by hand; there is nothing to do about it but for `unpackCStringUtf8#`: applied to a literal it is, call and all, the list of the characters.

## Whole numbers

An `Integer` and a `Natural` are one value for the machine, `lit_whole` and `lit`, and have none of GHC's constructors `IS`, `IP`, `IN`, `NS`, `NB`.

- A constructor applied to a literal is the number: `(lit_whole (pos 5))`, `(lit 5)`.
- As functions, `IS` and `IP` are `(lam (op add (lit_whole (pos 0)) (var 0)))`, `IN` is `(lam (op monus (lit_whole (pos 0)) (op add (lit_whole (pos 0)) (var 0))))`, `NS` and `NB` are `(lam (var 0))`.
- A `case` with such a constructor among its alternatives is `(case E (other TESTS no_alt))`. A test is `(case (op lt A B) (alt 0 NO (alt 1 YES no_alt)))`. For a `Natural` there is one test, *number less than bound*, with `NS` under YES. For an `Integer` the first test is *number less than bound*, with `IN` under YES, and under NO stands the second one, *bound less than number*, with `IP` under YES and `IS` under NO. The bounds follow from what GHC says about these constructors.
- Under a test, an alternative `CON x -> E` is `(case FIELD (other E no_alt))`, where `x` is what this `case` binds. FIELD is the number `N` itself for `NS` and `NB`, `(op add (lit_int (pos 0)) N)` for `IS`, `(op add (lit 0) N)` for `IP`, and `(op add (lit 0) (op monus (lit_whole (pos 0)) N))` for `IN`. If GHC has no alternative for the constructor, the default one stands there without such a `case`, and if there is none either, `raise`.

## Tags

`dataToTag#` at a type with the constructors 0 to n, with whichever name GHC gives the operation, is the function `(lam (case (var 0) (alt 0 (lit_int (pos 0)) (alt 1 (lit_int (pos 1)) .. no_alt))))`; `tagToEnum#` is `(lam (case (var 0) (alt_lit 0 (con 0) (alt_lit 1 (con 1) .. no_alt))))`. Where the type is not known, it is refused.

## Refusals

At the place of what has no form stands `(refused "WHY")`, WHY being a Haskell string in your words, without a line break. A definition with a refusal in it is the line `NAME = refused "WHY" EXPR`, with the reason of the first one, and the whole text behind it.
