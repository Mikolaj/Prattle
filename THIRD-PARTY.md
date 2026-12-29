# Parts by other authors

Prattle is licensed under the GNU General Public License, version 3 or, at your option, any later version; the text of version 3 is in [LICENSE](LICENSE). The parts below are by other authors and stay under their licenses, whose texts are in [LICENSES/](LICENSES):

- [Rattle](#rattle), and the projects from which its zlib example began
- [GHC](#ghc)
- [nofib](#nofib), whose text is not included here
- [Liquid Haskell](#liquid-haskell)
- [Credits that no license requires](#credits-that-no-license-requires)

## Rattle

[Rattle](https://github.com/anthropics/rattle), commit 3237c1496bb7566637d2bacf51c67d8c984d4e56, is under the Apache License 2.0, [LICENSES/Apache-2.0.txt](LICENSES/Apache-2.0.txt). Its file `NOTICE` says:

```
Rattle
Copyright 2026 Anthropic PBC

This product includes software developed at Anthropic PBC.
```

### Files that come from Rattle

| File here | From | Changed |
|---|---|---|
| `checked/proofs/symbols/Parsing.antt` | `rattle/examples/zlib/format/proofs/Parsing.antt` | no |
| `checked/proofs/symbols/Takes.antt` | `rattle/examples/zlib/format/proofs/Takes.antt` | one import |
| `checked/zlib/types.antt` | the tables of `rattle/examples/zlib/format/src/tables.rt` | written as AnTT |
| `checked/programs/Zlib.hs` | the specification in `rattle/examples/zlib/format/specs` | rewritten in Haskell, with different loops, output, errors and tables |
| `checked/old/decoder/Pure.antt` and `Parsers.antt` | the specification in `rattle/examples/zlib/format/specs`, by way of `checked/programs/Zlib.hs` | translated by hand from the Haskell |
| `checked/old/decoder/Deep.antt`, the lemmas `short-append`, `short-replicate`, `short-set` and `short-take` | `rattle/examples/zlib/format/proofs/Lengths.antt` | which of them are `pub` |
| `checked/old/decoder/Facts.antt`, the definition `Short` | `rattle/examples/zlib/format/proofs/Lengths.antt` | no |
| `checked/old/decoder/Theorem.antt`, the definition `IsRight` | the contract of `main` in `rattle/examples/zlib/decompress/src/main.rt` | written for lists of numbers |
| `loop/programs/InflateLoop.hs` | `fast` in `rattle/examples/zlib/inflate/src/symbols.rt`, and what it calls there, in `inflate/src/table.rt`, `common/src/bits.rt`, `common/src/output.rt` and `bytes/src/lib.rt` | rewritten in Haskell, with the window as a list; `decoded` and its tables are new |
| `loop/programs/PrefixCode.hs` | `Code::set` in `rattle/examples/zlib/common/src/code.rt`, and `reversed_byte` in `common/src/tables.rt` | rewritten in Haskell, with maps; `codeOf` is new |
| `loop/programs/SceneFight.hs` | `by_halves` in `rattle/examples/ray_tracer/ordinary/src/search.rt`, and what it calls there, in `ordinary/src/ties.rt` and in `optics/src/lib.rt` | rewritten in Haskell; `findInCopies` and `moved` are new |
| `main.rt` of `sums`, `loan`, `payslip` and `waterbill` in `rattle/crates/`, `ExitsWith` in `rattle/shell/specs/Lib.antt`, and `rattle/shell/proofs/Lib.antt` | `rattle/examples/zlib/compress/src/main.rt`, `Exits` in `rattle/examples/zlib/cli/specs/Filter.antt`, and `rattle/examples/zlib/compress/proofs/Lib.antt` | a different function in the middle, with its proof; for `loan`, `payslip` and `waterbill` a different status after a failed call |
| `partners/rows.table`, the lines `quote` | words of contracts in `rattle/library` | no |

Some of the quoted contracts are in files that Anthropic changed from Rust's standard library: MIT or Apache-2.0, Copyright (c) The Rust Project Contributors.

### Projects that Rattle names

`rattle/NOTICE` names three of these files as close to the code of other projects, which are here under their licenses too:

- `common/src/bits.rt`, for `Bits`, `refill` and `skip` of `InflateLoop.hs`: fdeflate 0.3.7, by the image-rs Developers, MIT or Apache-2.0, and zlib-rs 0.6.9, (C) 2024 Trifecta Tech Foundation, Zlib license, [LICENSES/zlib-rs.txt](LICENSES/zlib-rs.txt)
- `common/src/output.rt`, for `slack`, `copyMatch`, `copyPeriodic` and the copy in `write` of `InflateLoop.hs`: zlib-ng, (C) 1995-2024 Jean-loup Gailly and Mark Adler, Zlib license, [LICENSES/zlib-ng.txt](LICENSES/zlib-ng.txt)
- `common/src/tables.rt`, for the reversed bytes of `PrefixCode.hs`: zlib, (C) 1995-2026 Jean-loup Gailly and Mark Adler, Zlib license, [LICENSES/zlib.txt](LICENSES/zlib.txt)

Rattle's `rattle/NOTICE` says of the example that the zlib files are from: "In examples/zlib, the specification, the fast decoder, the block writer and many lemmas began from earlier crates of ours, which carry these projects' notices." These projects are:

- flate2: MIT or Apache-2.0; Copyright (c) 2014-2026 Alex Crichton; [LICENSES/flate2.txt](LICENSES/flate2.txt)
- libdeflate: MIT; Copyright 2016 Eric Biggers and 2024 Google LLC; [LICENSES/libdeflate.txt](LICENSES/libdeflate.txt)
- zlib: Zlib; (C) 1995-2026 Jean-loup Gailly and Mark Adler; [LICENSES/zlib.txt](LICENSES/zlib.txt)
- zstd: used under BSD-3-Clause; Copyright (c) Meta Platforms, Inc. and affiliates; [LICENSES/zstd.txt](LICENSES/zstd.txt)

It also says that the crates of the example take the outline of their theorems from lean-zip: Apache-2.0, Copyright 2026 Kim Morrison.

## GHC

The [Glasgow Haskell Compiler](https://gitlab.haskell.org/ghc/ghc), release 9.14.2, commit 4639fd4387874d24e236db0ed3ed9e8642455677, is under the Glasgow Haskell Compiler License, a BSD license with three clauses: [LICENSES/GHC.txt](LICENSES/GHC.txt), and [LICENSES/ghc-internal.txt](LICENSES/ghc-internal.txt) for its library `ghc-internal`.

### Tests

`ghc-tests/list.tsv` has the names of the tests of GHC's testsuite, with their flags and the names of their files, extracted from its `.T` files; `ghc-tests/list.py` has some words of these files as patterns. The programs and their outputs are not in this repository: `ghc-tests/make.sh fetch` gets them. GHC's `testsuite/LICENSE` is the same license, and names a few files with another one.

### Text of the compiler and of its library

`checked/originals.record` has text of both: entries and comments of `compiler/GHC/Builtin/primops.txt.pp`, with different line breaks, and definitions of `ghc-internal`, printed as Core by the plugin of Prattle. In `trusted/cuts.core` some definitions are those of `ghc-internal` with a small change: `$crotate_2` of `GHC.Internal.Bits`, and the shifts of `GHC.Internal.Base`, `GHC.Internal.Int` and `GHC.Internal.Word`. The files that all these are from say in their headers:

- `primops.txt.pp`: (c) 2010 The University of Glasgow
- `GHC.Internal.Base`: (c) The University of Glasgow, 1992-2002
- `GHC.Internal.Bits`: (c) The University of Glasgow 2001
- `GHC.Internal.Bignum.Integer`: (c) Sylvain Henry 2019, (c) Herbert Valerio Riedel 2014
- `GHC.Internal.Classes`: (c) The University of Glasgow, 1992-2002
- `GHC.Internal.Control.Exception.Base`: (c) The University of Glasgow 2001
- `GHC.Internal.Exception`: (c) The University of Glasgow, 1998-2002
- `GHC.Internal.Int`: (c) The University of Glasgow 1997-2002
- `GHC.Internal.Magic`, `GHC.Internal.Types`: (c) The University of Glasgow 2009
- `GHC.Internal.Word`: (c) The University of Glasgow, 1997-2002
- `GHC.Internal.Bignum.Natural`: nothing
- `GHC.Internal.Unicode.Char.UnicodeData.GeneralCategory`: BSD-3-Clause, maintained by The GHC Developers

`checked/old/lazy/Program.antt` also has definitions of `ghc-internal`, printed as Core and written as AnTT. Of its modules, `Classes` is in the list above; `GHC.Internal.Bignum.Natural` has no header, and the headers of the others say:

- `GHC.Internal.Base`, `GHC.Internal.Enum`: (c) The University of Glasgow, 1992-2002
- `GHC.Internal.Data.OldList`: (c) The University of Glasgow 2001
- `GHC.Internal.List`, `GHC.Internal.Num`: (c) The University of Glasgow 1994-2002
- `GHC.Internal.Real`: (c) The University of Glasgow, 1994-2002

`loop/programs/SwitchPlan.hs` has `createSwitchPlan` and what it needs from `compiler/GHC/Cmm/Switch.hs`, Copyright 2002, The University Court of the University of Glasgow, with lists instead of `Data.Map`, numbers instead of labels, and shorter comments. `planFor` and `fromCases` are new.

### Examples from the documentation

`checked/tests/Manual.hs` has worked examples from the documentation of `GHC.Internal.List`, (c) The University of Glasgow 1994-2002, with the results that it gives.

`checked/manual/` has the worked examples from the documentation of GHC's library, of `ghc-internal` and of `base`, extracted by a script, each as a binding; the head of each file names the module. (c) The University of Glasgow and others, as the heads of these modules say, under the same license.

## nofib

`checked/programs/Board.hs`, `Move.hs`, `Puzzle.hs` and `Gcd.hs` are programs of [nofib](https://gitlab.haskell.org/ghc/nofib), GHC's suite of benchmarks. nofib as a whole states no license, and neither do these four programs, while some others in it name a license, from public domain to the GPL. So they are not in this repository: `checked/nofib.sh` writes them from your copy of nofib.

## Liquid Haskell

`liquid/originals/` has examples of [Liquid Haskell](https://github.com/ucsd-progsys/liquidhaskell) from these repositories, each file unchanged. `liquid/convert.py` turns them into plain programs and properties when the tests are run, and none of the results is in this repository. `liquid/originals.tsv` has the hash of each file.

| Repository | Commit | License | Copyright, as the license has it |
|---|---|---|---|
| [EquationalReasoningInLiquidHaskell](https://github.com/nikivazou/EquationalReasoningInLiquidHaskell) | e79da2ef5f258048dd581376d559c2d92fe44273 | MIT, [LICENSES/EquationalReasoningInLiquidHaskell.txt](LICENSES/EquationalReasoningInLiquidHaskell.txt) | Copyright (c) 2018 Niki Vazou |
| [co-liquid](https://github.com/lykmast/co-liquid) | fd781af246f1a4b508e903796fdd5e76bc47ac23 | MIT, [LICENSES/co-liquid.txt](LICENSES/co-liquid.txt) | Copyright (c) 2021 Niki Vazou |
| [liquid-meta](https://github.com/nikivazou/liquid-meta) | c3e9f85529ab6d1135ca886bfb2808737e134f22 | MIT, [LICENSES/liquid-meta.txt](LICENSES/liquid-meta.txt) | Copyright (c) 2021 Niki Vazou |
| [liquidhaskell](https://github.com/ucsd-progsys/liquidhaskell) | 2fb32eb94bcb441e15e099db3a21edd394284a64 | BSD-3-Clause, [LICENSES/liquidhaskell.txt](LICENSES/liquidhaskell.txt) | Copyright (c) 2013-2014, Ranjit Jhala |
| [liquidhaskell-tutorial](https://github.com/ucsd-progsys/liquidhaskell-tutorial) | 077437f37e77d13a28ffabbf9be0330f88055ba6 | MIT, [LICENSES/liquidhaskell-tutorial.txt](LICENSES/liquidhaskell-tutorial.txt) | Copyright (c) 2015 Ranjit Jhala |
| [propositional-equality](https://github.com/nikivazou/propositional-equality) | 71e811b771d4ac20630496751a9b6542dfb46005 | MIT, [LICENSES/propositional-equality.txt](LICENSES/propositional-equality.txt) | its license names no holder |
| [verified_string_matching](https://github.com/nikivazou/verified_string_matching) | abdd611a0758467f776c59c3d6c9e4705d36a3a0 | BSD-3-Clause, [LICENSES/verified_string_matching.txt](LICENSES/verified_string_matching.txt) | Copyright (c) 2016, Niki Vazou |

### Parts of `liquidhaskell` by others

Parts of the repository `liquidhaskell` are by others, or have a separate license there:

- `liquid-prelude` and `liquid-finfield`: BSD-3-Clause; Copyright (c) 2013-2014, Ranjit Jhala; [LICENSES/liquid-prelude.txt](LICENSES/liquid-prelude.txt), [LICENSES/liquid-finfield.txt](LICENSES/liquid-finfield.txt)
- `tests/benchmarks/vector-algorithms-0.5.4.2`: BSD-3-Clause; Copyright (c) 2008-2010 Dan Doel, and for one module Copyright (c) 2004 Paul Hsieh; [LICENSES/vector-algorithms.txt](LICENSES/vector-algorithms.txt)
- `tests/benchmarks/stitch-lh`: BSD-3-Clause; Copyright (c) 2020, Richard Eisenberg, and (c) 2021, Facundo Dominguez; [LICENSES/stitch-lh.txt](LICENSES/stitch-lh.txt)
- `tests/benchmarks/cse230`: MIT; Copyright (c) 2014 Dr. Kat; [LICENSES/cse230.txt](LICENSES/cse230.txt)
- `tests/benchmarks/bytestring-0.9.2.1`: its files say "BSD-style" and name the University of Glasgow, David Roundy, Simon Marlow, Don Stewart, Bjorn Bringert, Duncan Coutts, Manuel M T Chakravarty, Gabriele Keller and Roman Leshchinskiy; `cbits/fpstring.c` has the text of its license
- `tests/benchmarks/esop2013-submission/Base.hs`: from `Data.Map`; its head says "BSD-style", (c) Daan Leijen 2002, (c) Andriy Palamarchuk 2008
- `tests/benchmarks/esop2013-submission/Splay.hs`: from `Data.Set.Splay` of the package [llrbtree](https://hackage.haskell.org/package/llrbtree) by Kazu Yamamoto, which its head does not say; BSD-3-Clause; Copyright (c) 2011, IIJ Innovation Institute Inc.; [LICENSES/llrbtree.txt](LICENSES/llrbtree.txt)
- `tests/benchmarks/esop2013-submission/GhcListSort.hs` has the sorts of `Data.List` in GHC's library `base`, current and earlier ones, and `tests/pos/Permutation.hs` its `permutations`; `tests/pos/ToyMVar.hs` and `tests/classes/pos/STMonad.hs` have some definitions unchanged from there: (c) The University of Glasgow, under the license of GHC's library, [LICENSES/ghc-internal.txt](LICENSES/ghc-internal.txt)
- `tests/pos/PersistentVector.hs` and `tests/pos/ClojurVector.hs`: their heads point at the source of Clojure's `PersistentVector`; `tests/ple/pos/Permutations.hs`: at `OldList.hs` of GHC's library; `tests/ple/pos/PadLeft.hs`: at the prelude of Dafny, for its theorems about lists. They name no other license

### Programs cut out for handwritten proofs

The programs of the next table are cut out of examples of two of these repositories, for handwritten proofs: the functions that a claim is about, their data types and most of the annotations of these, line by line. Proofs and what they import are left out, except for two lemmas in `CorrectCompilers.hs`, one of which is named by the function `compApp`. What an annotation there says has been proved by Liquid Haskell; none of Prattle's theorems is about it, unless a comment in those modules quotes it. The claims are stated again, as functions and as properties in our words, in the modules `NAMESides.hs` beside six of them and `NAMEProps.hs` in `checked/properties/`, and in the comments there.

| File in `checked/programs/` | From | Changed |
|---|---|---|
| `AppendAssoc.hs` | `src/02-Reasoning-About-Programs.lhs` of EquationalReasoningInLiquidHaskell | the name of the module, there `Lists` |
| `CorrectCompilers.hs` | `src/CorrectCompilers.hs` of EquationalReasoningInLiquidHaskell | what it uses of `Language.Haskell.Liquid.Equational`, from `liquid-prelude`, is at its end instead of the import |
| `FoldrUniversal.hs` | `tests/benchmarks/popl18/ple/pos/FoldrUniversal.hs` of liquidhaskell | no |
| `Ackermann.hs` | `tests/benchmarks/popl18/nople/pos/Ackermann.hs` of liquidhaskell | no |
| `MonadList.hs` | `tests/ple/pos/MonadList.hs` of liquidhaskell | no |
| `PadLeft.hs` | `tests/ple/pos/PadLeft.hs` of liquidhaskell | no |
| `RBTree_height.hs` | `tests/pos/RBTree_height.hs` of liquidhaskell | what it uses of `Language.Haskell.Liquid.Prelude`, from `liquid-prelude`, is at its end instead of the import |
| `ListISort_perm.hs` | `tests/pos/ListISort_perm.hs` of liquidhaskell | no |

### Repositories without a license

Two more repositories, [RTick](https://github.com/nikivazou/RTick), commit b6b9228f37a6a91f90da0d323abfa1196a32d4ca and [cbcast-lh](https://github.com/lsd-ucsc/cbcast-lh), commit a904cbe538cb3b193d5054dd8a460be3065504ee, state no license. So none of their text is here: `liquid/make.sh fetch` gets them if you want to run their examples, and `ci/run.sh full` calls it.

## Credits that no license requires

- The generator of random numbers in `loop/haskell/Tries.hs` is SplitMix64 by Steele, Lea and Flood, with the constants of Sebastiano Vigna.
- One of the sieves in `checked/programs/Lazy.hs` follows Richard Bird.
- The numbers in the tables of `checked/programs/Zlib.hs` are those of RFC 1951.
