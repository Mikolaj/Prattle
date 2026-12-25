-- | usage: states antt COUNT LONG > Tests.antt  writes the tests for AnTT
--          states COUNT LONG < Tests.antt       prints the states of each test
-- COUNT is the argument of 'programs' and 'starts', LONG the number of steps
-- for a random program.
module Main (main) where

import Data.List (unfoldr)
import Data.Map.Strict qualified as Map
import Machine
import Names
import Numeric.Natural (Natural)
import PrintText
import ReadProgram
import System.Environment (getArgs)
import System.IO
import Tests

main :: IO ()
main = do
  hSetEncoding stdin utf8
  hSetEncoding stdout utf8
  args <- getArgs
  case args of
    ["antt", count, long] -> putStr $ unlines $ forAnTT (read count) (read long)
    [count, long] -> do
      s <- getContents
      let program = either error id (readProgram s >>= resolve)
          named name = Map.findWithDefault (error name) name program
      mapM_ (putStrLn . showState . fmap spelled)
            [ t | (s0, n) <- starts (read count) (read long)
                , t <- trace n (fmap named s0) ]
    _ -> fail "usage: states [antt] COUNT LONG"

-- | A state, those after each of the next steps, and the last one again,
-- computed by 'steps'.
trace :: Natural -> State Named -> [State Named]
trace n0 s0 = go n0 s0
 where
  go 0 s = [s, steps meaning n0 s0]
  go n s = s : go (n - 1) (step meaning s)

-- | The program, and the same traces as definitions with 200 tests each.
forAnTT :: Int -> Natural -> [String]
forAnTT count long =
  [ "from Deep.Core use Expr, add, alt, alt_lit, app, band, bind, bor, bxor, case, con, def, eq, "
    ++ "fdiv, fmod, lam, letrec, lit, lit_int, lit_whole, lt, monus, no_alt, "
    ++ "no_def, op, other, power, quot, raise, rem, times, top, var"
  , "from Deep.Machine use State, argument, broken, built, closure, delayed, "
    ++ "exact, halt, integer, knot, number, operand, operate, ready, select, "
    ++ "step, steps, ∅, ◌at◌, ◌▹◌"
  , "from Prim.Native.Nat use suc, zero, ℕ"
  , "from RattleIntegers.Integer use negsuc, pos"
  , "from std.List use List, [], ◌∷◌"
  , "", "pub data Name : Type 0 where" ]
  ++ [ "  " ++ name ++ " : Name" | (name, _) <- defs ]
  ++ [ "", "unfoldable pub program : Name → Expr Name" ]
  ++ [ "program " ++ name ++ " = " ++ showExpr e | (name, e) <- defs ]
  ++ [ "", "go : ℕ → State Name → List (State Name) → List (State Name)"
     , "go zero s rest = s ∷ rest"
     , "go (suc n) s rest = s ∷ go n (step program s) rest"
     , "", "trace : ℕ → State Name → List (State Name) → List (State Name)"
     , "trace n s rest = go n s (steps program n s ∷ rest)" ]
  ++ concat [ definition i p | (i, p) <- zip [0 :: Int ..] (parts tests) ]
 where
  defs = programs count
  tests = starts count long
  parts = unfoldr (\xs -> if null xs then Nothing else Just (splitAt 200 xs))
  definition i p =
    [ "", "part" ++ show i ++ " : List (State Name)", "part" ++ show i ++ " ="
    , concat [ "  trace " ++ show n ++ " " ++ showState s ++ " (\n"
             | (s, n) <- p ]
      ++ "  []" ++ map (const ')') p ]
