# Parts by other authors

Prattle is licensed under the GNU General Public License, version 3 or, at your option, any later version; the text of version 3 is in [LICENSE](LICENSE). The parts below come from others and stay under their licenses, whose texts are in [LICENSES/](LICENSES).

## Rattle

[Rattle](https://github.com/anthropics/rattle), commit 3237c1496bb7566637d2bacf51c67d8c984d4e56, is under the Apache License 2.0, [LICENSES/Apache-2.0.txt](LICENSES/Apache-2.0.txt). Its file `NOTICE` says:

```
Rattle
Copyright 2026 Anthropic PBC

This product includes software developed at Anthropic PBC.
```

| File here | From | Changed |
|---|---|---|
| `checked/proofs/symbols/Parsing.antt` | `rattle/examples/zlib/format/proofs/Parsing.antt` | no |
| `checked/proofs/symbols/Takes.antt` | `rattle/examples/zlib/format/proofs/Takes.antt` | one import |
| `checked/zlib/types.antt` | the tables of `rattle/examples/zlib/format/src/tables.rt` | written as AnTT |
| `checked/programs/Zlib.hs` | the specification in `rattle/examples/zlib/format/specs` | rewritten in Haskell, with different loops, output, errors and tables |
| `main.rt` of `sums`, `loan` and `payslip` in `rattle/crates/`, `ExitsWith` in `rattle/shell/specs/Lib.antt`, and `rattle/shell/proofs/Lib.antt` | `rattle/examples/zlib/compress/src/main.rt`, `Exits` in `rattle/examples/zlib/cli/specs/Filter.antt`, and `rattle/examples/zlib/compress/proofs/Lib.antt` | a different function in the middle, with its proof; `loan` and `payslip` each have their own exit status after a failed call |
| `partners/rows.table`, the lines `quote` | words of contracts in `rattle/library` | no |

Some of the quoted contracts are in files that Anthropic changed from Rust's standard library: MIT or Apache-2.0, Copyright (c) The Rust Project Contributors.

Rattle's `rattle/NOTICE` says of the example that the zlib files are from: "In examples/zlib, the specification, the fast decoder, the block writer and many lemmas began from earlier crates of ours, which carry these projects' notices." These projects are:

- flate2: MIT or Apache-2.0; Copyright (c) 2014-2026 Alex Crichton; [LICENSES/flate2.txt](LICENSES/flate2.txt)
- libdeflate: MIT; Copyright 2016 Eric Biggers and 2024 Google LLC; [LICENSES/libdeflate.txt](LICENSES/libdeflate.txt)
- zlib: Zlib; (C) 1995-2026 Jean-loup Gailly and Mark Adler; [LICENSES/zlib.txt](LICENSES/zlib.txt)
- zstd: used under BSD-3-Clause; Copyright (c) Meta Platforms, Inc. and affiliates; [LICENSES/zstd.txt](LICENSES/zstd.txt)

It also says that the crates of the example take the outline of their theorems from lean-zip: Apache-2.0, Copyright 2026 Kim Morrison.

## GHC

The [Glasgow Haskell Compiler](https://gitlab.haskell.org/ghc/ghc), release 9.14.2, commit 4639fd4387874d24e236db0ed3ed9e8642455677, is under the Glasgow Haskell Compiler License, a BSD license with three clauses: [LICENSES/GHC.txt](LICENSES/GHC.txt), and [LICENSES/ghc-internal.txt](LICENSES/ghc-internal.txt) for its library `ghc-internal`.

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

## nofib

`checked/programs/Board.hs`, `Move.hs`, `Puzzle.hs` and `Gcd.hs` are programs of [nofib](https://gitlab.haskell.org/ghc/nofib), GHC's suite of benchmarks. nofib as a whole states no license, and neither do these four programs, while some others in it name a license, from public domain to the GPL. So they are not in this repository: `checked/nofib.sh` writes them from your copy of nofib.

## Credits that no license requires

- The generator of random numbers in `loop/haskell/Tries.hs` is SplitMix64 by Steele, Lea and Flood, with the constants of Sebastiano Vigna.
- One of the sieves in `checked/programs/Lazy.hs` follows Richard Bird.
- The numbers in the tables of `checked/programs/Zlib.hs` are those of RFC 1951.
