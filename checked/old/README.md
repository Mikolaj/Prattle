# Old proofs, kept unchanged

Each folder is a proof, over an earlier design of Prattle or over one that exists beside the present design, with a theorem that no current proof has. These files are no longer developed: a folder is removed when a current proof has its theorems. The file `theorems` in each folder says what it is kept for.

`need` is more than an old proof. It is over the current trusted machine, and a part of what [connects this machine with GHC](../../README.md#from-the-machine-to-ghc): evaluation by name, as in the theorems, agrees with evaluation by need. The tests check it again with AnTT, as `check.old-need`, and the other four likewise.

```sh
python3 checked/old/old.py        # puts them together in MADE/old and has AnTT check them without its cache
python3 checked/old/old.py TREE   # takes one
```

| Tree | Summary | What would make it superfluous |
|---|---|---|
| [`decoder`](#decoder) | a hand-translated zlib decoder is right | a proof of `prototype` from its Core; `checked/proofs/symbols` has one loop of it |
| [`lazy`](#lazy) | theorems about infinite lists | a line `lazy Lazy fib prime crossedPrime` in `checked/proofs.list` |
| [`need`](#need) | evaluation by need agrees with evaluation by name | a machine by need in `trusted/` |
| [`say`](#say) | what the possible verdicts of a claim prove | the same lemmas beside a Haskell library of claims in the kit |
| [`endless`](#endless) | three nonterminating functions have no plain function | nothing yet |

The files of `decoder`, `lazy` and `say` have not been changed since, except for comments; modules on which no theorem rests are left out. Three proofs in `need/Heaps.antt` have cases for the four operations that have been added to the trusted machine since.

## `decoder`

- **Design:** `checked/programs/Zlib.hs` translated to AnTT by hand, with fuel for each recursion that is not on the structure of a list, before there was a machine for GHC's Core.
- **`Theorem.antt`:** on every list of bytes and with any fuel of at least 8 for each byte plus 65536, the translated decoder terminates without an exception, with the output and the exit status that the specification of Rattle's zlib example requires.
- **What it does not say:** anything about GHC's Core. That the translation is right is not proved.

## `lazy`

- **Design:** infinite lists as functions from a position to the element there, `flow` in `Types.antt`. `checked/tree/Open.antt` now has a similar type, which these proofs do not use.
- **`Fib`, `Sieve`, `Same`, `Primes`:** for every number n the machine on GHC's Core of `fib`, `prime` and `crossedPrime` of `checked/programs/Lazy.hs` reaches the n-th Fibonacci number, and for both sieves the n-th prime, with positions counted from 0.
- **What it rests on,** instead of the current trusted files:
  - a copy of the machine of that time, `Core.antt` and `Machine.antt`, which has no `Int#` and no `Integer`;
  - the Core as the printer of that time printed it, `Program.antt`.

## `need`

- **Design:** a second machine that evaluates by need, with a heap of cells, over the current trusted machine.
- **`Agree.antt`, `Reading.antt`:** for every program whose top-level names are in a list, and for every expression:
  - it reaches a value or an exception exactly where the trusted machine, by name, does;
  - its value corresponds: the same number, or the same constructor or body of a function, with fields or variables that correspond;
  - where it finds a value that depends on itself, the trusted machine does not terminate.
- **What it does not say:** that GHC evaluates by need as this machine does.

## `say`

- **Design:** claims about programs as Haskell values, for which a run gives yes, no or not known; without the machine.
- **`Say.antt`:** what a yes and a no prove for each connective, and the converses. Not every converse holds:
  - Those of `\/` and `one_of` from no and of `==>` from yes have a principle of classical logic as a premise, LLPO and Markov's. For `\/` and `==>` it is shown that no weaker one is enough.
  - Those of `every` from yes and of `some_of` from no are refuted.
  - Some of the others require that more effort never withdraws a verdict, and `every` from no fails without this.

## `endless`

- **Design:** over the current `checked/tree/Equation.antt`.
- **`LoopsForever.antt`:** for three functions that never terminate, `Solves`, which each hand file has to prove, is refuted: for every plain function, every size and every condition that holds for some argument.
