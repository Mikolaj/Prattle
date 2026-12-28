{-# LANGUAGE ExtendedDefaultRules, DeriveFoldable #-}
-- The worked examples of GHC.Internal.Data.Foldable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Foldable_4 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Monoid (Product (..), Sum (..))
import GHC.Internal.Data.Foldable hiding (all, and, any, concat, concatMap, elem, foldl, foldl1, foldr, foldr1, length, mapM_, maximum, minimum, notElem, null, or, product, sequence_, sum, unzip)
import GHC.Internal.Data.Function (on)

data Tree a = Empty | Leaf a | Node (Tree a) a (Tree a) deriving (Show, Foldable)

t_1310 :: [P__.Int]  -- [Char]
t_1310 = P__.map P__.fromEnum (P__.show (
    (
      maximumBy (compare `on` length) ["Hello", "World", "!", "Longest", "bar"]
      )
  ))

t_1337 :: [P__.Int]  -- [Char]
t_1337 = P__.map P__.fromEnum (P__.show (
    (
      minimumBy (compare `on` length) ["Hello", "World", "!", "Longest", "bar"]
      )
  ))

