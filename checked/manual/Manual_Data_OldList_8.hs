{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.OldList of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_OldList_8 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.OldList hiding (all, and, any, concat, concatMap, elem, foldl, foldl1, foldr, foldr1, length, mapM_, maximum, minimum, notElem, null, or, product, sequence_, sum, unzip)
import GHC.Internal.Data.Function (on)


t_336 :: [P__.Int]  -- Maybe [Char]
t_336 = P__.map P__.fromEnum (P__.show (
    (
      find ('a' `elem`) ["john", "marcus", "paul"]
      )
  ))

t_367 :: [P__.Int]  -- [Int]
t_367 = P__.map P__.fromEnum (P__.show (
    (
      findIndices (`elem` "aeiou") "Hello World!"
      )
  ))

t_370 :: [P__.Int]  -- [Int]
t_370 = P__.map P__.fromEnum (P__.show (
    (
      findIndices (\l -> length l > 3) ["a", "bcde", "fgh", "ijklmnop"]
      )
  ))

t_849 :: [P__.Int]  -- ([Char], [Char])
t_849 = P__.map P__.fromEnum (P__.show (
    (
      partition (`elem` "aeiou") "Hello World!"
      )
  ))

t_943 :: [P__.Int]  -- [[Integer]]
t_943 = P__.map P__.fromEnum (P__.show (
    (
      insertBy (\x y -> compare (length x) (length y)) [1, 2] [[1], [1, 2, 3], [1, 2, 3, 4]]
      )
  ))

t_962 :: [P__.Int]  -- [Char]
t_962 = P__.map P__.fromEnum (P__.show (
    (
      maximumBy (\x y -> compare (length x) (length y)) ["Hello", "World", "!", "Longest", "bar"]
      )
  ))

t_985 :: [P__.Int]  -- [Char]
t_985 = P__.map P__.fromEnum (P__.show (
    (
      minimumBy (\x y -> compare (length x) (length y)) ["Hello", "World", "!", "Longest", "bar"]
      )
  ))

t_1846 :: [P__.Int]  -- [[Char]]
t_1846 = P__.map P__.fromEnum (P__.show (
    (
      sortOn length ["jim", "creed", "pam", "michael", "dwight", "kevin"]
      )
  ))

