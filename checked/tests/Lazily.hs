-- | What is evaluated, and what must not be: cases that were written down while
-- Prattle was designed. Beside each is the value that it should have, written
-- by hand; `check.byHand` checks that GHC gives it.
module Lazily where

import Data.List (find)
import Data.Maybe (fromMaybe)
import Data.Word (Word64)
import Ints
import Numeric.Natural (Natural)

is :: Ints a => a -> a -> Int
is x said = if ints x == ints said then 1 else 0

at :: [Natural] -> Natural -> Natural
at (x : xs) n = if n == 0 then x else at xs (n - 1)
at [] _ = 7

-- | An element that throws, before the requested one.
each_saidPast :: [Int]
each_saidPast = [at [0, 3 - 4, 2] 2 `is` 2, at (0 : (3 - 4) : 2 : each) 5 `is` 5, at [0, 3 - 4] 9 `is` 7] where each = map (+ 3) [0 ..]

each_throwsAt :: [Int]
each_throwsAt = [fromIntegral (at [0, 3 - 4, 2] 1)]

-- | Values that are defined by themselves. The first two need a value that is
-- not computed yet: GHC may detect this, or run forever.
each_endlessKnots :: [Int]
each_endlessKnots = [let x = x + 1 in x, let x = x in x]

each_saidKnots :: [Int]
each_saidKnots =
  [ take 3 (let xs = 1 : xs in xs) `is` [1, 1, 1 :: Int]
  , (let { xs = 1 : map (+ 1) ys; ys = 10 : map (* 2) xs } in (take 4 xs, take 4 ys)) `is` ([1, 11, 3, 23], [10, 2, 22, 6 :: Int])
  , take 8 fibs `is` [0, 1, 1, 2, 3, 5, 8, 13] ]

fibs :: [Natural]
fibs = 0 : 1 : zipWith (+) fibs (tail fibs)

-- | A default, or an argument, that throws and is not used.
each_saidUnused :: [Int]
each_saidUnused =
  [ fromMaybe (error "absent") (lookup 2 [(1, 5), (2, 6 :: Int)]) `is` 6
  , fromMaybe (error "x") (Just 3) `is` (3 :: Int)
  , const 1 (undefined :: Int) `is` (1 :: Int)
  , snd (undefined :: Int, 4 :: Int) `is` 4 ]

each_throwsUsed :: [Int]
each_throwsUsed = [fromMaybe (error "absent") (lookup 3 [(1, 5), (2, 6)])]

-- | A `let` that throws, on a path that does not use it.
quotients :: Int -> Int
quotients n | n == 0 = 0 | n > 50 = 1 | otherwise = q + r where { q = 100 `div` n; r = 100 `mod` n }

inside :: Int -> Int -> [Int] -> [Int]
inside h m xs = map (\x -> if m == 0 then x else x + q) xs where q = h `div` m

ratio :: Either Int (Int, Int) -> Int
ratio e = let { n = either id fst e; d = either (const 0) snd e; q = quot n d } in case d of { 0 -> 0; _ -> q }

headed :: [Int] -> Int
headed xs = let y = head xs in case xs of { [] -> 0; _ -> y + 1 }

each_saidLate :: [Int]
each_saidLate = [quotients 0 `is` 0, quotients 60 `is` 1, quotients 7 `is` 16, inside 100 0 [1, 2] `is` [1, 2], inside 100 7 [1, 2] `is` [15, 16], ratio (Left 3) `is` 0, ratio (Right (7, 2)) `is` 3, headed [] `is` 0, headed [4] `is` 5]

-- | Two recursive calls in a `let`, of which one is used: if the unused one
-- were evaluated, it would take 2 ^ 31 calls.
halves :: [Int] -> Int
halves [] = 0
halves (x : xs) | x > 0 = a | otherwise = b where { a = halves xs; b = 1 + halves xs }

each_saidHalves :: [Int]
each_saidHalves = [halves (take 30 (cycle [1, 0])) `is` 15]

-- | A search that stops in an infinite list, and nested loops of the library.
each_saidSearch :: [Int]
each_saidSearch =
  [ find (> 100) [1 :: Integer ..] `is` Just 101
  , find (> 100) [1 :: Int ..] `is` Just 101
  , sum (map (+ 1) [1 .. 3 :: Int]) `is` 9
  , map (\n -> sum (map (* 2) [1 .. n])) [0, 3, 100 :: Int] `is` [0, 12, 10100]
  , map (\n -> length (filter even [1 .. n])) [0, 3, 100 :: Int] `is` [0, 1, 50]
  , head [(a, b) | a <- [1 ..], b <- [1 .. a], a * a + b * b == (65 :: Int)] `is` (7, 4) ]

-- | A product that outgrows the small form of an `Integer` on the way, at 21,
-- and a sum that wraps around at 2 ^ 64.
each_products :: [Int]
each_products = [fromInteger (product [1 .. n] `mod` 1000000007) | n <- [18 .. 25]]

added :: Word64 -> [Word64] -> Word64
added !acc [] = acc
added !acc (x : xs) = added (acc + x) xs

each_saidRound :: [Int]
each_saidRound = [fromIntegral (added maxBound [3, 5]) `is` (7 :: Int)]
