-- | A test module for the operations that have a row. Each is tested at edge
-- values. Those on bits are also tested at random values, and at 8 bits
-- at all values or pairs of values. A shift of 16 or 32 bits is tested at
-- each distance, and one of 64 bits at the edge values, of which four are
-- distances below 64. The results are `Int`s. `test.py` compares GHC with the
-- machine on this module.
-- It detects an operation with another meaning or another order of its results,
-- even where GHC's table does not say so.
module PrimTest (primTest) where

import Data.List (intercalate, isInfixOf)
import Primitives (Entry (..), Row (..), arguments, entries, rows)

-- | Takes GHC's table and the rows.
primTest :: String -> String -> String
primTest table rowText = unlines
  ( [ "{-# LANGUAGE MagicHash, UnboxedTuples #-}", "-- Written by PrimTest.hs. Not edited by hand.", "module Prims where", "import GHC.Exts", "edges :: [Int]"
    , "edges = [0, 1, 2, -1, 5, 127, 128, 255, 32768, 40000, 2147483648, 4294967295, 9223372036854775807, -9223372036854775808]"
    , "values :: [Int]", "values = edges ++ " ++ show (take 9 (map signed (iterate (\s -> (s * 6364136223846793005 + 1442695040888963407) `mod` 2 ^ (64 :: Int)) 69)))
    , "ends :: Int -> Int -> Int -> Bool", "ends least a b = b /= -1 || a /= least", "{-# NOINLINE ends #-}" ]
  ++ concat [ test scheme e | Row scheme names _ <- rows rowText, n <- names, e@(Entry c m _ _) <- entries table, m == n, c /= "", scheme `notElem` [["printer"], ["byte"], ["word"], ["distance"]], n `notElem` addresses ] )
 -- GHC's result for these depends on where a value lies in memory, so no run
 -- can show that a result is right
 where addresses = ["reallyUnsafePtrEquality#"]

test :: [String] -> Entry -> [String]
test scheme (Entry c n t _) = case reverse (arguments t) of
  r : back | args@(_ : _) <- reverse back ->
    concat [ [ "t_" ++ c ++ more ++ " :: [Int]"
      , "t_" ++ c ++ more ++ " = concat [ " ++ result ("(" ++ n ++ ") " ++ unwords (zipWith argument args vars)) r ++ " | " ++ intercalate ", " (zipWith from vars lists ++ defined args) ++ " ]" ]
      | (more, lists) <- ("", map (const (if onBits then "values" else "edges")) args) : [ l | onBits, '8' `elem` n, l <- every args ] ++ [ ("_distances", ["values", "[0 .. " ++ show (w - 1) ++ "]"]) | take 1 scheme == ["shift"], w <- [16, 32 :: Int], show w `isInfixOf` n ] ]
    ++ concat [ [ "none_" ++ c ++ " :: [Int]", "none_" ++ c ++ " = concat [ [" ++ intercalate ", " (each ("(" ++ n ++ ") " ++ unwords (zipWith argument args vars)) r) ++ "] | (I# a, I# b) <- " ++ show pairs ++ " ]" ] | pairs@(_ : _) <- [nothing args] ]
  _ -> []
 where
  vars = ["a", "b", "c"]
  onBits = take 1 scheme `elem` map pure ["digits", "flip", "swap", "shift", "ones", "leading", "trailing"]
  from v list = "I# " ++ v ++ " <- " ++ list
  -- all values of 8 bits; the pairs are split into four lists, since the
  -- machine has a limit for a list; the distance of a shift is less than 8
  every args = case args of
    [_] -> [("_every", ["[0 .. 255]"])]
    [_, "Int#"] -> [("_every", ["[0 .. 255]", "[0 .. 7]"])]
    _ -> [ ("_every" ++ show q, ["[" ++ show (64 * q) ++ " .. " ++ show (64 * q + 63) ++ "]", "[0 .. 255]"]) | q <- [0 .. 3 :: Int] ]
  -- calls for which GHC promises nothing: a division by 0, or by a number whose
  -- digits at this width are all 0; the least number divided by -1, except at 8
  -- bits; a shift by the width or more, or by less than 0
  nothing :: [String] -> [(Integer, Integer)]
  nothing args = case args of
    a : _ | take 1 scheme == ["shift"] -> [ (x, d) | x <- [1, -1], d <- [-1, toInteger (bitsOf a), toInteger (bitsOf a) + 1, 2 ^ (63 :: Int) - 1, -(2 ^ (63 :: Int))] ]
          | scheme `elem` [["quot"], ["rem"], ["quotRem"]] -> [ (x, d) | x <- [0, 5, -1], d <- 0 : [ 2 ^ bitsOf a | bitsOf a < 64 ] ] ++ [ (-(2 ^ (bitsOf a - 1)), -1) | take 1 a == "I", bitsOf a > 8 ]
    _ -> []
  -- Excludes division by 0, and of the least number by -1, where the processor
  -- stops GHC's program. At 8 bits it does not stop it: the result is the least
  -- number again.
  -- `ends` checks for this and is not inlined: where GHC 9.14.2 knows at -O1
  -- that the divisor is -1, it divides before it checks for the least number,
  -- and the program stops.
  -- A shift by the width or more has no result either.
  defined (a : _) | take 1 scheme == ["shift"] = ["I# b >= 0", "I# b < " ++ show (bitsOf a)]
  defined args = if take 1 scheme `elem` [["quot"], ["rem"], ["quotRem"]] then concat [ by a | a <- drop 1 args ] else []
  by a = ("I# (" ++ back a (argument a "b") ++ ") /= 0")
       : [ "ends (-" ++ show (2 ^ (w - 1) :: Integer) ++ ") (I# (" ++ back a (argument a "a") ++ ")) (I# (" ++ back a (argument a "b") ++ "))" | 'I' : _ <- [a], a /= "Int8#", let w = bitsOf a ]

-- | The width of a numeric type in bits.
bitsOf :: String -> Int
bitsOf t = case filter (`elem` ['0' .. '9']) t of { "" -> 64; ds -> read ds }

signed :: Integer -> Integer
signed z = if z < 2 ^ (63 :: Int) then z else z - 2 ^ (64 :: Int)

-- | Converts an `Int#` to this type, and back.
argument, back :: String -> String -> String
argument t v = case t of
  "Int#" -> v
  "Word#" -> "(int2Word# " ++ v ++ ")"
  -- covers the number of each character, those above 255 too
  "Char#" -> "(chr# (word2Int# (remWord# (int2Word# " ++ v ++ ") 1114112##)))"
  'I' : _ -> "(intTo" ++ t ++ " " ++ v ++ ")"
  _ -> "(wordTo" ++ t ++ " (int2Word# " ++ v ++ "))"
back t e = case t of
  "Int#" -> e
  "Word#" -> "word2Int# (" ++ e ++ ")"
  "Char#" -> "ord# (" ++ e ++ ")"
  'I' : _ -> "int" ++ width t ++ "ToInt# (" ++ e ++ ")"
  _ -> "word2Int# (word" ++ width t ++ "ToWord# (" ++ e ++ "))"
 where
  width = filter (`elem` ['0' .. '9'])

-- | The list of the parts of a result. `each` repeats the expression in each
-- part, so that the list has its length even where the expression has no
-- value.
result :: String -> String -> String
result e r = case parts r of
  [a, b] -> "case " ++ e ++ " of (# x, y #) -> [I# (" ++ back a "x" ++ "), I# (" ++ back b "y" ++ ")]"
  _ -> "[I# (" ++ back r e ++ ")]"

each :: String -> String -> [String]
each e r = case parts r of
  [a, b] -> ["case " ++ e ++ " of (# x, _ #) -> I# (" ++ back a "x" ++ ")", "case " ++ e ++ " of (# _, y #) -> I# (" ++ back b "y" ++ ")"]
  _ -> ["I# (" ++ back r e ++ ")"]

parts :: String -> [String]
parts r = case words r of { "(#" : ws -> map (filter (/= ',')) (filter (/= "#)") ws); _ -> [] }
