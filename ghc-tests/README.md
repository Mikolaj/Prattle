# GHC's tests on the machine

GHC's testsuite has programs to run, each with its expected output. This folder prints such a program as Core, links it, runs its `main` on the machine and compares the output with GHC's file. This measures how much of Haskell Prattle supports, on tests that others have chosen, and it tests the printer, the linker and the machine on programs that were not written for this project. It proves nothing.

```
cabal run prattle-tests -- ghc-tests                      # all of them, 66 minutes of one CPU
cabal run prattle-tests -- ghc-tests.arrows/              # a folder, or a test by its name
ghc-tests/make.sh fetch                                   # brings GHC's tests, some 190 MB, once
ghc-tests/make.sh look arrows/should_run/arrowrun004      # all that is known of one
ghc-tests/make.sh report                                  # what stops how many
```

**The kind `ghc-tests` is in the tier `full` only.** Its tests are named after the folder and the test in GHC's testsuite, and `list.tsv` has them with their flags and with the names of the files that they compare with. GHC's files are not in this repository: `make.sh fetch` gets them from GHC's GitLab, at the commit of the release 9.14.2, and `ci/run.sh full` calls it. Without them every test is reported as not run, and none counts as wrong. With GHC 9.12.5 no test is run, since the list is for the other release. Some of these programs contain Template Haskell code, which GHC runs when it compiles them, as it does in its testsuite; the programs run only on the machine.

**The testsuite is under the license of GHC,** [GHC.txt](../LICENSES/GHC.txt); its file `testsuite/LICENSE` names a few tests with a different license. `list.tsv` was made from its `.T` files by `list.py`, using GHC's test driver, which runs no test there.

## What a pass says, and what it rests on

- **The output on stdout is the same as GHC's, and so are the words on stderr,** except for what GHC's test driver also leaves out of the comparison, such as empty lines at the end. If the program has to end with an uncaught exception, the machine throws after exactly the output that GHC has written before; the message of the exception is not compared, and the test passes *under a condition*. The same holds if GHC's testsuite ignores the output.
- **It is one run,** on the input that is part of the program.
- **It relies on two files that no theorem uses and that are not in `trusted/`.** In GHC, `IO` is a function from a token to a token and a result. Here the token has the text that was written so far, and `Console.hs`, with `console.cuts`, defines how writing to a handle changes it. These two files replace definitions of GHC and drop the content of what is thrown. The program, and GHC's `>>=` for `IO`, stay unchanged. The tests `console/` compare small programs, `IOTests.hs`, on the machine with the same programs compiled by GHC, and `fault.console` plants eleven faults in the two files, each of which these tests have to detect.

## The results

With GHC 9.14.2, on 2026-12-28, of the 1,408 tests of the list:

| | Tests |
|---|---|
| right | 584 |
| refused by the linker, for a name without a meaning | 775 |
| refused by the plugin: GHC may use a handwritten rule, and then runs different code from what is printed | 25 |
| refused by GHC, also without the plugin | 1 |
| not finished within 200 million steps | 14 |
| other: three of those in `known.tsv`; three that need a command before the compiler; two that call `exitWith`, whose number the machine cannot report; and one for which GHC with the plugin takes over 90 seconds, because of a flag that this test sets | 9 |

**No test shows a value that GHC excludes.** Six write a different output from GHC's file, or throw, and `known.tsv` has the reason for each. For four of them the file has the output of optimised code, and when compiled without optimisation, as every test is here, GHC's program writes the same as the machine. One checks whether two pointers are the same: GHC says no with optimisation and yes without it, and the machine always says no, as GHC is always allowed to. And one shifts by 1000, whose result GHC does not specify. Three of the six are among the refused ones.

In 40 of the 775 the missing names do not matter for the output: no run reaches them.

**What stops the 775.** Most lack many things at once, so the second column shows how many lack only this one.

| What has no meaning here | Tests that need it | Tests that lack only it |
|---|---|---|
| `IORef`, `ST` | 512 | 8 |
| arrays | 504 | 25 |
| C and raw memory | 462 | 8 |
| `unsafeEqualityProof`, `nospec` and `typeError`, which GHC treats specially, so that their definitions do not say what they mean | 406 | 16 |
| weak pointers, stable names | 395 | 1 |
| threads, `MVar`, STM | 354 | 13 |
| exceptions that are caught | 340 | 0 |
| a pattern or a literal that the plugin refuses | 163 | 3 |
| `Double` and `Float` | 135 | 88 |
| packages that are not printed, such as `directory`, `process` and the printer of Template Haskell | 126 | 27 |
| modules of `base` outside `ghc-internal`, such as `Text.Printf` | 55 | 23 |
| a name that neither its module, as printed, nor GHC's table of operations has; for 26 of the tests it is one of the library's `ReadP`, which a derived `Read` reaches | 38 | 27 |
| other operations of GHC | 23 | 6 |
| the runtime's call stacks and tables | 12 | 0 |

`tests/9.14.2/ghc-tests.tsv` has the verdict of each test. The words of a failure:

| Message | Meaning |
|---|---|
| `refused: ..` | the linker finds no meaning for a name; after the colon are the kinds of these names |
| `refused, though no run reaches it: ..` | the same, but the output is right if a missing name only counts where the run reaches it |
| `no answer: no end` | not finished within 200 million steps, or a limit of time or memory was reached |
| `no answer: GHC takes too long` | GHC with the plugin takes more than 90 seconds |
| `different: ..` | a different text from GHC's, or an exception that GHC does not throw. This is always red, except for the tests in `known.tsv`, which has the reason for each |

**The list** has 1,408 of the 2,140 tests of the release that run a program. The others are left out by rule, and `list.tsv` has the reason for each: runtime system and its options 191, another machine 122, GHC as the subject 97, C code or the C interface 87, speed or memory 85, profiling and coverage 69, skipped on this machine 58, marked as broken by GHC 20, without a source 3.
