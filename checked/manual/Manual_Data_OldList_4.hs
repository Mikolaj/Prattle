{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.OldList of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_OldList_4 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.OldList


t_536 :: [P__.Int]  -- [Integer]
t_536 = P__.map P__.fromEnum (P__.show (
    (
      nubBy (>) [1, 2, 3, 2, 1, 5, 4, 5, 3, 2]
      )
  ))

t_567 :: [P__.Int]  -- [Char]
t_567 = P__.map P__.fromEnum (P__.show (
    (
      delete 'a' "banana"
      )
  ))

t_570 :: [P__.Int]  -- [String]
t_570 = P__.map P__.fromEnum (P__.show (
    (
      delete "not" ["haskell", "is", "not", "awesome"]
      )
  ))

t_580 :: [P__.Int]  -- [Integer]
t_580 = P__.map P__.fromEnum (P__.show (
    (
      deleteBy (<=) 4 [1..10]
      )
  ))

t_583 :: [P__.Int]  -- [Integer]
t_583 = P__.map P__.fromEnum (P__.show (
    (
      deleteBy (/=) 5 [5, 5, 4, 3, 5, 2]
      )
  ))

t_599 :: [P__.Int]  -- [Char]
t_599 = P__.map P__.fromEnum (P__.show (
    (
      "Hello World!" \\ "ell W"
      )
  ))

t_604 :: [P__.Int]  -- [Integer]
t_604 = P__.map P__.fromEnum (P__.show (
    (
      take 5 ([0..] \\ [2..4])
      )
  ))

endless_607 :: [P__.Int]  -- [Integer]
endless_607 = [P__.length (P__.show (
    (
      take 5 ([0..] \\ [2..])
      )
  ))]

t_618 :: [P__.Int]  -- [Char]
t_618 = P__.map P__.fromEnum (P__.show (
    (
      "dog" `union` "cow"
      )
  ))

t_651 :: [P__.Int]  -- [Integer]
t_651 = P__.map P__.fromEnum (P__.show (
    (
      unionBy (>) [3, 4, 5] [1, 2, 3, 4, 5, 6]
      )
  ))

t_666 :: [P__.Int]  -- [Integer]
t_666 = P__.map P__.fromEnum (P__.show (
    (
      [1,2,3,4] `intersect` [2,4,6,8]
      )
  ))

t_715 :: [P__.Int]  -- [Char]
t_715 = P__.map P__.fromEnum (P__.show (
    (
      take 1 (intersperse undefined ('a' : undefined))
      )
  ))

t_718 :: [P__.Int]  -- [Char]
t_718 = P__.map P__.fromEnum (P__.show (
    (
      take 2 (intersperse ',' ('a' : undefined))
      )
  ))

t_723 :: [P__.Int]  -- [Char]
t_723 = P__.map P__.fromEnum (P__.show (
    (
      intersperse ',' "abcde"
      )
  ))

t_726 :: [P__.Int]  -- [Integer]
t_726 = P__.map P__.fromEnum (P__.show (
    (
      intersperse 1 [3, 4, 5]
      )
  ))

t_749 :: [P__.Int]  -- [Char]
t_749 = P__.map P__.fromEnum (P__.show (
    (
      take 5 (intercalate undefined ("Lorem" : undefined))
      )
  ))

t_752 :: [P__.Int]  -- [Char]
t_752 = P__.map P__.fromEnum (P__.show (
    (
      take 6 (intercalate ", " ("Lorem" : undefined))
      )
  ))

t_757 :: [P__.Int]  -- [Char]
t_757 = P__.map P__.fromEnum (P__.show (
    (
      intercalate ", " ["Lorem", "ipsum", "dolor"]
      )
  ))

t_760 :: [P__.Int]  -- [Integer]
t_760 = P__.map P__.fromEnum (P__.show (
    (
      intercalate [0, 1] [[2, 3], [4, 5, 6], []]
      )
  ))

t_763 :: [P__.Int]  -- [Integer]
t_763 = P__.map P__.fromEnum (P__.show (
    (
      intercalate [1, 2, 3] [[], []]
      )
  ))

t_774 :: [P__.Int]  -- [[Char]]
t_774 = P__.map P__.fromEnum (P__.show (
    (
      take 1 (transpose ['a' : undefined, 'b' : undefined])
      )
  ))

t_779 :: [P__.Int]  -- [[Integer]]
t_779 = P__.map P__.fromEnum (P__.show (
    (
      transpose [[1,2,3],[4,5,6]]
      )
  ))

t_784 :: [P__.Int]  -- [[Integer]]
t_784 = P__.map P__.fromEnum (P__.show (
    (
      transpose [[10,11],[20],[],[30,31,32]]
      )
  ))

endless_789 :: [P__.Int]  -- [[a]]
endless_789 = [P__.length (P__.show (
    (
      transpose (repeat [])
      )
  ))]

t_852 :: [P__.Int]  -- ([Integer], [Integer])
t_852 = P__.map P__.fromEnum (P__.show (
    (
      partition even [1..10]
      )
  ))

t_855 :: [P__.Int]  -- ([Integer], [Integer])
t_855 = P__.map P__.fromEnum (P__.show (
    (
      partition (< 5) [1..10]
      )
  ))

t_872 :: [P__.Int]  -- [Char]
t_872 = P__.map P__.fromEnum (P__.show (
    (
      take 1 (snd (mapAccumL (\_ x -> (undefined, x)) undefined ('a' : undefined)))
      )
  ))

t_928 :: [P__.Int]  -- [Integer]
t_928 = P__.map P__.fromEnum (P__.show (
    (
      insert (-1) [1, 2, 3]
      )
  ))

t_931 :: [P__.Int]  -- [Char]
t_931 = P__.map P__.fromEnum (P__.show (
    (
      insert 'd' "abcefg"
      )
  ))

t_934 :: [P__.Int]  -- [Integer]
t_934 = P__.map P__.fromEnum (P__.show (
    (
      insert 4 [1, 2, 3, 5, 6, 7]
      )
  ))

t_965 :: [P__.Int]  -- (Integer, Integer)
t_965 = P__.map P__.fromEnum (P__.show (
    (
      minimumBy (\(a, b) (c, d) -> compare (abs (a - b)) (abs (c - d))) [(10, 15), (1, 2), (3, 5)]
      )
  ))

t_988 :: [P__.Int]  -- (Integer, Integer)
t_988 = P__.map P__.fromEnum (P__.show (
    (
      minimumBy (\(a, b) (c, d) -> compare (abs (a - b)) (abs (c - d))) [(10, 15), (1, 2), (3, 5)]
      )
  ))

t_1005 :: [P__.Int]  -- Int
t_1005 = P__.map P__.fromEnum (P__.show (
    (
      genericLength [1, 2, 3] :: Int
      )
  ))

t_1007 :: [P__.Int]  -- Float
t_1007 = P__.map P__.fromEnum (P__.show (
    (
      genericLength [1, 2, 3] :: Float
      )
  ))

t_1346 :: [P__.Int]  -- [Integer]
t_1346 = P__.map P__.fromEnum (P__.show (
    (
      deleteFirstsBy (>) [1..10] [3, 4, 5]
      )
  ))

t_1349 :: [P__.Int]  -- [Integer]
t_1349 = P__.map P__.fromEnum (P__.show (
    (
      deleteFirstsBy (/=) [1..10] [1, 3, 5]
      )
  ))

t_1372 :: [P__.Int]  -- [[Char]]
t_1372 = P__.map P__.fromEnum (P__.show (
    (
      group "Mississippi"
      )
  ))

t_1375 :: [P__.Int]  -- [[Integer]]
t_1375 = P__.map P__.fromEnum (P__.show (
    (
      group [1, 1, 1, 2, 2, 3, 4, 5, 5]
      )
  ))

t_1386 :: [P__.Int]  -- [[Integer]]
t_1386 = P__.map P__.fromEnum (P__.show (
    (
      groupBy (\a b -> b - a < 5) [0..19]
      )
  ))

t_1394 :: [P__.Int]  -- [[Integer]]
t_1394 = P__.map P__.fromEnum (P__.show (
    (
      groupBy (/=) [1, 1, 1, 2, 3, 1, 4, 4, 5]
      )
  ))

