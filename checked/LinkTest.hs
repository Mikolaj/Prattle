-- | Small inputs for the linker with their expected results, at least one for
-- each way in which the linker can stop at a name or can confuse it with
-- another.
-- `linktest.sh` runs them with GHC, `test.py Linking` on the machine.
module LinkTest (Case (..), cases, outcome, wrong) where

import Data.List (sortOn)
import Link

-- | The main module is @M@. `expected` is compared with 'outcome'.
data Case = Case { label :: String, sources :: Sources, roots :: [String], expected :: [String] }

-- | The messages of the stops, in the order of the names, then each definition
-- that is reached.
outcome :: Case -> [String]
outcome c = map (message marks defs) (sortOn (\(Stop n _ _) -> n) failed) ++ [ spelled marks (name d) ++ " = " ++ written marks d | d <- defs ]
 where marks = mark (sources c) "M"
       Linked defs failed = link "M" (sources c) (map (nameIn "M") (roots c))

wrong :: [String]
wrong = [ unlines (("WRONG " ++ label c) : outcome c) | c <- cases, outcome c /= expected c ] ++ [ "WRONG text\n" ++ text | text /= unlines wanted ]
 where text = programText (mark small "M") (reached (link "M" small [Name "M" "f"]))
       small = (Sources [("M", "`f = (op lt `. {- add -} raise)\n`. = (lam (var 0))")] [] "" "" "")
       wanted =
         [ "-- Written by the linker, trusted/Link.hs. Not edited by hand.", "", "from Deep.Core use Expr, lam, lt, op, raise, top, var", "from Prim.Native.Nat use ℕ"
         , "from RattleIntegers.Integer use negsuc, pos", "from native.Bool use eqb", "from std.Bool use cond", "from std.Path use refl, ◌≡◌", "", "pub data Name : Type 0 where"
         , "  z`f : Name", "  z`dot : Name", "", "unfoldable pub program : Name → Expr Name", "program z`f = (op lt (top z`dot) {- add -} raise)", "program z`dot = (lam (var 0))", ""
         , "-- a number for each name, and back: names can be compared. Not trusted.", "unfoldable pub place : Name → ℕ", "place z`f = 0", "place z`dot = 1", ""
         , "unfoldable pub named : ℕ → Name", "named n = cond (eqb n 0) z`f (cond (eqb n 1) z`dot (z`f))", "", "pub back : (d : Name) → named (place d) ≡ d", "unfolding named place"
         , "back z`f = refl", "back z`dot = refl" ]

cases :: [Case]
cases =
  [ own "breadth first, each once" ["`f = (app `g (app `h `f))", "`g = (app `k raise)", "`h = `k", "`k = (con 0)"] ["f"]
      ["z`f = (app (top z`g) (app (top z`h) (top z`f)))", "z`g = (app (top z`k) raise)", "z`h = (top z`k)", "z`k = (con 0)"]
  , own "bindings with nearly the same name are kept apart" ["`step = `step_2", "`step_2 = `step'", "`step' = (con 3)"] ["step"]
      ["z`step = (top z`step_2)", "z`step_2 = (top z`step')", "z`step' = (con 3)"]
  , own "colons, dots and equality signs in names" ["`f = (app `$f:+: (app `== `.))", "`$f:+: = (con 1)", "`== = (con 2)", "`. = (con 3)"] ["f"]
      ["z`f = (app (top z`$f:+:) (app (top z`==) (top z`dot)))", "z`$f:+: = (con 1)", "z`== = (con 2)", "z`dot = (con 3)"]
  , own "comments are not part of the program" ["`f = (app (field 1 {- $p1(%,%) -}) {- `g {- text -} {- |- -} `h)", "`h = (con 0) -- 12ab", "", "-- `h = raise"] ["f"]
      ["z`f = (app (field 1 {- $p1(%,%) -}) {- `g {- text -} {- |- -} (top z`h))", "z`h = (con 0)"]
  , own "refused, missing, and nothing is reached" ["`g = refused \"no form\""] ["g", "f"]
      ["M:f: the module does not have it (GHC drops a definition that is not exported if it inlines it where it is used), or has two things of this name, such as the same field in two records; called by the command line", "M:g: refused by the plugin: \"no form\"; called by the command line"]
  , own "names with a bracket" ["`f = (app `$c() (con 0))", "`$c = (con 1)", "`$c() = (con 2)", "`g = (app raise `$c(,))"] ["f", "g"]
      [ "M:$c(: a name with a bracket, which AnTT does not have; called by z`f", "M:$c(,: a name with a bracket, which AnTT does not have; called by z`g"
      , "z`f = (app (top z`$c()) (con 0))", "z`g = (app raise (top z`$c(,)))" ]
  , own "two names that are one in AnTT" ["`f = (app `. (app `k `dot))", "`. = (con 1)", "`dot = (con 2)", "`k = (con 3)"] ["f"]
      [ "M:dot: M:. has the same name in AnTT, z`dot; called by z`f", "z`f = (app (top z`dot) (app (top z`k) (top z`dot)))", "z`dot = (con 1)", "z`k = (con 3)", "z`dot = (con 2)" ]
  , own "a name twice in a module" ["`g = (con 1)", "`f = `g", "`g = (con 2)"] ["f"] ["M:f: its text, cuts.core or moved.modules cannot be read: g is defined twice; called by the command line"]
  , own "a line that defines nothing" ["`f = (con 1)", "`g  (con 1)"] ["f"] ["M:f: its text, cuts.core or moved.modules cannot be read: not a definition: `g  (con 1); called by the command line"]
  , own "at most twelve callers" ([ "`a" ++ show i ++ " = `a" ++ show (i + 1) | i <- [1 .. 13 :: Int] ] ++ ["`a14 = `b"]) ["a1"]
      (("M:b: the module does not have it (GHC drops a definition that is not exported if it inlines it where it is used), or has two things of this name, such as the same field in two records; called by z`a14 < z`a13 < z`a12 < z`a11 < z`a10 < z`a9 < z`a8 < z`a7 < z`a6 < z`a5 < z`a4 < z`a3")
        : [ "z`a" ++ show i ++ " = (top z`a" ++ show (i + 1) ++ ")" | i <- [1 .. 13 :: Int] ] ++ ["z`a14 = (top z`b)"])
  , Case "one name in several modules" (Sources [("M", "`f = (app `g (app `A.B:g `A':g))"), ("A.B", "`g = `h\n`h = (con 2)"), ("A'", "`g = (con 3)")] ghc "" "" "") ["f", "GHC.Internal.Base:g"]
      ["M:g: the module does not have it (GHC drops a definition that is not exported if it inlines it where it is used), or has two things of this name, such as the same field in two records; called by z`f", "z`f = (app (top z`g) (app (top A_B`g) (top A'`g)))", "Base`g = (con 9)", "A_B`g = (top A_B`h)", "A'`g = (con 3)", "A_B`h = (con 2)"]
  , Case "cuts" (Sources [("M", "`f = (app `GHC.Internal.Base:g (app `GHC.Internal.Base:h (app `GHC.Internal.Base:k `GHC.Internal.Gone:x)))\n`k = raise")] ghc
        "-- a remark\n`GHC.Internal.Base:g = `h -- 12ab\n\n`GHC.Internal.Base:h = original -- 34cd\n`GHC.Internal.Gone:x = (con 6)\n`M:k = (con 7)" "GHC.Internal.Base:h\nGHC.Internal.Base:k" "") ["f", "k"]
      [ "GHC.Internal.Base:k: built into GHC, and cuts.core says nothing about it; called by z`f"
      , "z`f = (app (top Base`g) (app (top Base`h) (app (top Base`k) (top Gone`x))))", "z`k = raise", "Base`g = (top Base`h)", "Base`h = (con 8)", "Gone`x = (con 6)" ]
  , Case "a line of the cuts without its backquote" (Sources [("M", "`f = `GHC.Internal.Base:g")] ghc "GHC.Internal.Base:g = (con 1)" "" "") ["f"]
      ["GHC.Internal.Base:g: its text, cuts.core or moved.modules cannot be read: not a definition: GHC.Internal.Base:g = (con 1); called by z`f", "z`f = (top Base`g)"]
  , Case "a module of the program with the name of a library module" (Sources [("M", "`f = (app `GHC.Internal.Base:g `GHC.Internal.List:l)"), ("GHC.Internal.Base", "`g = (con 1)")] ghc "" "" "") ["f"]
      [ "GHC.Internal.Base:g: the program has a module of this name and GHC's library too, and the name does not say which; called by z`f"
      , "z`f = (app (top Base`g) (top List`l))", "List`l = (top Base`g)" ]
  , Case "a module of the program with the mark of one of the library" (Sources [("M", "`f = (app `List:l `GHC.Internal.List:l)"), ("List", "`l = (con 1)")] [("GHC.Internal.List", "`l = (con 2)")] "" "" "") ["f"]
      ["GHC.Internal.List:l: List:l has the same name in AnTT, List`l; called by z`f", "z`f = (app (top List`l) (top List`l))", "List`l = (con 1)", "List`l = (con 2)"]
  , Case "primitive operations, and a missing module"
      (Sources [("M", "`f = (app `GHC.Internal.Prim:+# (app `GHC.Internal.Prim:no# (app `GHC.Internal.Prim:stub# (app `GHC.Internal.Prim:coerce `Gone:x))))")]
        [(prim, "`+# = (con 1)\n`stub# = refused \"no row\"\n`coerce = (lam (var 0))")] "" "GHC.Internal.Prim:coerce" "") ["f"]
      [ "GHC.Internal.Prim:no#: not in primops.txt.pp by this name: an operation on vectors or an access to memory; called by z`f"
      , "GHC.Internal.Prim:stub#: a primitive operation without a meaning: \"no row\"; called by z`f", "Gone:x: the module Gone is not printed; called by z`f"
      , "z`f = (app (top Prim`+#) (app (top Prim`no#) (app (top Prim`stub#) (app (top Prim`coerce) (top Gone`x)))))", "Prim`+# = (con 1)", "Prim`coerce = (lam (var 0))" ]
  , Case "modules of an older GHC" (Sources [("M", "`f = (app `GHC.Num.Integer:add (app `GHC.Prim:+# (app `GHC.CString:lazy (app `GHC.Num.Integer:own `GHC.Prim:no#))))")]
        [(prim, "`+# = (con 1)"), ("GHC.Num.Integer", "`add = raise\n`own = `GHC.Prim:+#"), ("GHC.CString", "`lazy = (con 3)"), ("GHC.Prim", "`+# = raise")]
        "`GHC.Internal.Bignum.Integer:add = (con 2) -- 12ab 34cd" "GHC.CString:lazy\nGHC.Prim:+#" "-- OLD NEW\n\nGHC.Num.Integer GHC.Internal.Bignum.Integer\nGHC.Prim GHC.Internal.Prim\nGHC.CString GHC.Internal.Types") ["f"]
      [ "GHC.CString:lazy: built into GHC, and cuts.core says nothing about it; called by z`f"
      , "GHC.Prim:no#: not in primops.txt.pp by this name: an operation on vectors or an access to memory; called by z`f"
      , "z`f = (app (top Bignum_Integer`add) (app (top Prim`+#) (app (top Types`lazy) (app (top Bignum_Integer`own) (top Prim`no#)))))"
      , "Bignum_Integer`add = (con 2)", "Prim`+# = (con 1)", "Bignum_Integer`own = (top Prim`+#)" ]
  , Case "a row of moved.modules that is none" (Sources [("M", "`f = `GHC.Internal.Base:g")] ghc "" "" "GHC.Prim") ["f"]
      ["GHC.Internal.Base:g: its text, cuts.core or moved.modules cannot be read: no row of moved.modules: GHC.Prim; called by z`f", "z`f = (top Base`g)"]
  , Case "one name in two modules that became one" (Sources [("M", "`f = (app `GHC.Internal.CString:g `GHC.Internal.Types:g)")]
        [("GHC.Internal.CString", "`g = (con 1)"), ("GHC.Internal.Types", "`g = (con 2)")] "" "" "GHC.Internal.CString GHC.Internal.Types") ["f"]
      [ "GHC.Internal.Types:g: GHC.Internal.CString:g has the same name in AnTT, Types`g; called by z`f", "z`f = (app (top Types`g) (top Types`g))", "Types`g = (con 1)", "Types`g = (con 2)" ]
  ]
 where
  own l ls = Case l (Sources [("M", unlines ls)] [] "" "" "")
  ghc = [("GHC.Internal.Base", "`g = (con 9)\n`g_2 = raise\n`h = (con 8)\n`k = (con 5)"), ("GHC.Internal.List", "`l = `GHC.Internal.Base:g")]
