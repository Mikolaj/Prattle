{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Functor.ZipList of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Functor_ZipList where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Functor.ZipList


t_25 :: [P__.Int]  -- [Integer]
t_25 = P__.map P__.fromEnum (P__.show (
    (
      (+) <$> [1, 2, 3] <*> [4, 5, 6]
      )
  ))

t_31 :: [P__.Int]  -- ZipList Integer
t_31 = P__.map P__.fromEnum (P__.show (
    (
      (+) <$> ZipList [1, 2, 3] <*> ZipList [4, 5, 6]
      )
  ))

t_34 :: [P__.Int]  -- ZipList (Integer, Integer, Integer, Integer)
t_34 = P__.map P__.fromEnum (P__.show (
    (
      (,,,) <$> ZipList [1, 2] <*> ZipList [3, 4] <*> ZipList [5, 6] <*> ZipList [7, 8]
      )
  ))

t_37 :: [P__.Int]  -- ZipList Double
t_37 = P__.map P__.fromEnum (P__.show (
    (
      ZipList [(+1), (^2), (/ 2)] <*> ZipList [5, 5, 5]
      )
  ))

