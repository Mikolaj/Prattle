{-# LANGUAGE ExtendedDefaultRules, DeriveFoldable #-}
-- The worked examples of GHC.Internal.Data.Foldable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Foldable_1 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Monoid (Product (..), Sum (..))
import GHC.Internal.Data.Foldable

data Tree a = Empty | Leaf a | Node (Tree a) a (Tree a) deriving (Show, Foldable)

t_118 :: [P__.Int]  -- [Integer]
t_118 = P__.map P__.fromEnum (P__.show (
    (
      fold [[1, 2, 3], [4, 5], [6], []]
      )
  ))

t_121 :: [P__.Int]  -- Sum Integer
t_121 = P__.map P__.fromEnum (P__.show (
    (
      fold $ Node (Leaf (Sum 1)) (Sum 3) (Leaf (Sum 5))
      )
  ))

endless_127 :: [P__.Int]  -- Semigroup a => Maybe a
endless_127 = [P__.length (P__.show (
    (
      fold (repeat Nothing)
      )
  ))]

t_132 :: [P__.Int]  -- [Integer]
t_132 = P__.map P__.fromEnum (P__.show (
    (
      take 12 $ fold $ map (\i -> [i..i+2]) [0..]
      )
  ))

t_134 :: [P__.Int]  -- Integer
t_134 = P__.map P__.fromEnum (P__.show (
    (
      sum $ take 4000000 $ fold $ map (\i -> [i..i+2]) [0..]
      )
  ))

t_150 :: [P__.Int]  -- Sum Integer
t_150 = P__.map P__.fromEnum (P__.show (
    (
      foldMap Sum [1, 3, 5]
      )
  ))

t_153 :: [P__.Int]  -- Product Integer
t_153 = P__.map P__.fromEnum (P__.show (
    (
      foldMap Product [1, 3, 5]
      )
  ))

t_156 :: [P__.Int]  -- [Integer]
t_156 = P__.map P__.fromEnum (P__.show (
    (
      foldMap (replicate 3) [1, 2, 3]
      )
  ))

t_224 :: [P__.Int]  -- Bool
t_224 = P__.map P__.fromEnum (P__.show (
    (
      foldr (||) False [False, True, False]
      )
  ))

t_227 :: [P__.Int]  -- Bool
t_227 = P__.map P__.fromEnum (P__.show (
    (
      foldr (||) False []
      )
  ))

t_230 :: [P__.Int]  -- [Char]
t_230 = P__.map P__.fromEnum (P__.show (
    (
      foldr (\c acc -> acc ++ [c]) "foo" ['a', 'b', 'c', 'd']
      )
  ))

t_247 :: [P__.Int]  -- Bool
t_247 = P__.map P__.fromEnum (P__.show (
    (
      foldr (||) False (True : repeat False)
      )
  ))

endless_252 :: [P__.Int]  -- Bool
endless_252 = [P__.length (P__.show (
    (
      foldr (||) False (repeat False ++ [True])
      )
  ))]

t_261 :: [P__.Int]  -- [Integer]
t_261 = P__.map P__.fromEnum (P__.show (
    (
      take 5 $ foldr (\i acc -> i : fmap (+3) acc) [] (repeat 1)
      )
  ))

t_321 :: [P__.Int]  -- Integer
t_321 = P__.map P__.fromEnum (P__.show (
    (
      foldl (+) 42 [1,2,3,4]
      )
  ))

t_328 :: [P__.Int]  -- [Char]
t_328 = P__.map P__.fromEnum (P__.show (
    (
      foldl (\acc c -> c : acc) "abcd" "efgh"
      )
  ))

endless_335 :: [P__.Int]  -- Integer
endless_335 = [P__.length (P__.show (
    (
      foldl (\a _ -> a) 0 $ repeat 1
      )
  ))]

t_380 :: [P__.Int]  -- Integer
t_380 = P__.map P__.fromEnum (P__.show (
    (
      foldr1 (+) [1..4]
      )
  ))

t_383 :: [P__.Int]  -- Integer
t_383 = P__.map P__.fromEnum (P__.show (
    (
      foldr1 (+) []
      )
  ))

t_386 :: [P__.Int]  -- Integer
t_386 = P__.map P__.fromEnum (P__.show (
    (
      foldr1 (+) Nothing
      )
  ))

t_389 :: [P__.Int]  -- Integer
t_389 = P__.map P__.fromEnum (P__.show (
    (
      foldr1 (-) [1..4]
      )
  ))

t_392 :: [P__.Int]  -- Bool
t_392 = P__.map P__.fromEnum (P__.show (
    (
      foldr1 (&&) [True, False, True, True]
      )
  ))

t_395 :: [P__.Int]  -- Bool
t_395 = P__.map P__.fromEnum (P__.show (
    (
      foldr1 (||) [False, False, True, True]
      )
  ))

endless_398 :: [P__.Int]  -- Integer
endless_398 = [P__.length (P__.show (
    (
      foldr1 (+) [1..]
      )
  ))]

t_420 :: [P__.Int]  -- Integer
t_420 = P__.map P__.fromEnum (P__.show (
    (
      foldl1 (+) [1..4]
      )
  ))

t_423 :: [P__.Int]  -- Integer
t_423 = P__.map P__.fromEnum (P__.show (
    (
      foldl1 (+) []
      )
  ))

t_426 :: [P__.Int]  -- Integer
t_426 = P__.map P__.fromEnum (P__.show (
    (
      foldl1 (+) Nothing
      )
  ))

t_429 :: [P__.Int]  -- Integer
t_429 = P__.map P__.fromEnum (P__.show (
    (
      foldl1 (-) [1..4]
      )
  ))

t_432 :: [P__.Int]  -- Bool
t_432 = P__.map P__.fromEnum (P__.show (
    (
      foldl1 (&&) [True, False, True, True]
      )
  ))

t_435 :: [P__.Int]  -- Bool
t_435 = P__.map P__.fromEnum (P__.show (
    (
      foldl1 (||) [False, False, True, True]
      )
  ))

endless_438 :: [P__.Int]  -- Integer
endless_438 = [P__.length (P__.show (
    (
      foldl1 (+) [1..]
      )
  ))]

t_456 :: [P__.Int]  -- [a]
t_456 = P__.map P__.fromEnum (P__.show (
    (
      toList Nothing
      )
  ))

t_459 :: [P__.Int]  -- [Integer]
t_459 = P__.map P__.fromEnum (P__.show (
    (
      toList (Just 42)
      )
  ))

t_462 :: [P__.Int]  -- [a]
t_462 = P__.map P__.fromEnum (P__.show (
    (
      toList (Left "foo")
      )
  ))

t_465 :: [P__.Int]  -- [Integer]
t_465 = P__.map P__.fromEnum (P__.show (
    (
      toList (Node (Leaf 5) 17 (Node Empty 12 (Leaf 8)))
      )
  ))

t_470 :: [P__.Int]  -- [Integer]
t_470 = P__.map P__.fromEnum (P__.show (
    (
      toList [1, 2, 3]
      )
  ))

t_488 :: [P__.Int]  -- Bool
t_488 = P__.map P__.fromEnum (P__.show (
    (
      null []
      )
  ))

t_491 :: [P__.Int]  -- Bool
t_491 = P__.map P__.fromEnum (P__.show (
    (
      null [1]
      )
  ))

t_498 :: [P__.Int]  -- Bool
t_498 = P__.map P__.fromEnum (P__.show (
    (
      null [1..]
      )
  ))

t_515 :: [P__.Int]  -- Int
t_515 = P__.map P__.fromEnum (P__.show (
    (
      length []
      )
  ))

