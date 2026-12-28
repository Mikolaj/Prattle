-- | The worked examples in the documentation of @GHC.Internal.List@, the
-- module of GHC's library that defines the functions of @Data.List@: those
-- that say what the result is for an infinite list or for `undefined`, or
-- which exception is thrown. (c) The University of Glasgow 1994-2002; see
-- THIRD-PARTY.md.
--
-- Each example is unchanged, except that a number has a type, and that a
-- function is imported from the library if every version of it has one with
-- this name. Beside each is the value that the documentation gives: in a
-- list `each_said..` each number has to be 1, which `check.byHand` checks in
-- GHC. The others throw or do not terminate.
module Manual where

import Data.List (iterate', unsnoc, (!?))
import Ints

is :: Ints a => a -> a -> Int
is x said = if ints x == ints said then 1 else 0

-- | Each `Char` as its number.
chars :: String -> [Int]
chars = map fromEnum

from1, from4 :: [Integer]
from1 = [1 ..]
from4 = [4 ..]

each_saidHeads, each_saidScans, each_saidParts, each_saidSpans, each_saidTests, each_saidZips :: [Int]
each_saidHeads =
  [ head from1 `is` 1
  , fmap (length . fst) (unsnoc [undefined :: Int]) `is` Just 0
  , fmap (head . fst) (unsnoc (1 : 2 : undefined :: [Integer])) `is` Just 1
  , null from1 `is` False
  , head (reverse [undefined, 1 :: Integer]) `is` 1 ]
each_saidScans =
  [ take 10 (scanl (+) 0 from1) `is` [0, 1, 3, 6, 10, 15, 21, 28, 36, 45]
  , chars (take 1 (scanl undefined 'a' (undefined :: [Int]))) `is` chars "a"
  , take 10 (scanl1 (+) from1) `is` [1, 3, 6, 10, 15, 21, 28, 36, 45, 55]
  , chars (take 1 (scanl1 undefined ('a' : undefined))) `is` chars "a"
  , take 1 (iterate undefined (42 :: Integer)) `is` [42]
  , take 10 (iterate not True) `is` [True, False, True, False, True, False, True, False, True, False]
  , take 10 (iterate (+ 3) (42 :: Integer)) `is` [42, 45, 48, 51, 54, 57, 60, 63, 66, 69]
  , take 10 (iterate id (1 :: Integer)) `is` [1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
  , take 10 (repeat (17 :: Integer)) `is` [17, 17, 17, 17, 17, 17, 17, 17, 17, 17]
  , take 10 (cycle [42 :: Integer]) `is` [42, 42, 42, 42, 42, 42, 42, 42, 42, 42]
  , take 10 (cycle [2, 5, 7 :: Integer]) `is` [2, 5, 7, 2, 5, 7, 2, 5, 7, 2]
  , take 1 (cycle (42 : undefined :: [Integer])) `is` [42] ]
each_saidParts =
  [ takeWhile (const False) (undefined : undefined :: [Int]) `is` []
  , take 1 (takeWhile (const True) (1 : undefined :: [Integer])) `is` [1]
  , take 0 (undefined :: [Int]) `is` []
  , take 2 (1 : 2 : undefined :: [Integer]) `is` [1, 2]
  , fst (splitAt 0 (undefined :: [Int])) `is` []
  , take 1 (fst (splitAt 10 (1 : undefined :: [Integer]))) `is` [1] ]
each_saidSpans =
  [ span undefined ([] :: [Int]) `is` ([], [])
  , fst (span (const False) (undefined : undefined :: [Int])) `is` []
  , take 1 (fst (span (const True) (1 : undefined :: [Integer]))) `is` [1]
  , take 10 (fst (span (const True) from1)) `is` [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
  , break undefined ([] :: [Int]) `is` ([], [])
  , fst (break (const True) (undefined : undefined :: [Int])) `is` []
  , take 1 (fst (break (const False) (1 : undefined :: [Integer]))) `is` [1]
  , take 10 (fst (break (const False) from1)) `is` [1, 2, 3, 4, 5, 6, 7, 8, 9, 10] ]
each_saidTests =
  [ and (False : repeat True) `is` False
  , or (True : repeat False) `is` True
  , any (> 3) from1 `is` True
  , all (> 3) from1 `is` False
  , (3 `elem` from1) `is` True
  , (3 `notElem` from1) `is` False ]
each_saidZips =
  [ zip ([] :: [Int]) (undefined :: [Int]) `is` []
  , zip ([] :: [Int]) from1 `is` []
  , zip from1 ([] :: [Int]) `is` []
  , (let f = undefined in zipWith f ([] :: [Int]) (undefined :: [Int]) :: [Int]) `is` []
  -- for these two the documentation says that no exception is thrown and that
  -- the result is `Nothing`
  , fmap fromEnum ("abc" !? 3) `is` Nothing
  , fmap fromEnum ("abc" !? (-1)) `is` Nothing ]

each_throwsEmpty, each_throwsUndefined, each_throwsPlaces :: [Int]
each_throwsEmpty =
  [ head [], length (tail ([] :: [Int])), last [], length (init ([] :: [Int])), foldl1 (+) [], foldr1 (+) [], maximum [], minimum [], length (cycle ([] :: [Int])) ]
each_throwsUndefined =
  [ maybe 0 (head . fst) (unsnoc (1 : undefined))
  , length (take 1 (iterate' undefined (42 :: Int)))
  , head (repeat undefined)
  , length (takeWhile (const False) (undefined :: [Int]))
  , length (fst (span (const False) (undefined :: [Int])))
  , length (fst (break (const True) (undefined :: [Int])))
  , length (reverse (1 : 2 : undefined :: [Int]))
  , length (zip (undefined :: [Int]) ([] :: [Int])) ]
each_throwsPlaces = [ fromEnum ("abc" !! 3), fromEnum ("abc" !! (-1)) ]

-- | According to the documentation the last three overflow GHC's stack, which
-- here counts as not finishing within the time limit.
each_endlessFolds, each_endlessTests, each_endlessStack :: [Int]
each_endlessFolds =
  [ fromInteger (last from1), length from1, fromInteger (foldl (+) 0 from1), fromInteger (foldl1 (+) from1), fromInteger (sum from1), fromInteger (product from1)
  , fromInteger (maximum from1), fromInteger (minimum from1), length (reverse from1) ]
each_endlessTests =
  [ fromEnum (and (repeat True)), fromEnum (or (repeat False)), fromEnum (any (> 3) [0, -1 :: Integer ..]), fromEnum (all (> 3) from4), fromEnum (3 `elem` from4), fromEnum (3 `notElem` from4) ]
each_endlessStack = [ fromInteger (foldr1 (+) from1), fromInteger (sum (scanr (+) 0 from1)), fromInteger (sum (scanr1 (+) from1)) ]
