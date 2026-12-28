{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Monoid of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Monoid where

import qualified Prelude as P__
import Prelude
import Data.Int
import Data.Monoid


t_28 :: [P__.Int]  -- Sum Int
t_28 = P__.map P__.fromEnum (P__.show (
    (
      mempty :: Sum Int
      )
  ))

t_30 :: [P__.Int]  -- Sum Int
t_30 = P__.map P__.fromEnum (P__.show (
    (
      Sum 1 <> Sum 2 <> Sum 3 <> Sum 4 :: Sum Int
      )
  ))

t_37 :: [P__.Int]  -- Sum Int
t_37 = P__.map P__.fromEnum (P__.show (
    (
      mconcat [1,2,3,4] :: Sum Int
      )
  ))

t_39 :: [P__.Int]  -- Sum Int
t_39 = P__.map P__.fromEnum (P__.show (
    (
      mconcat [] :: Sum Int
      )
  ))

t_45 :: [P__.Int]  -- Product Int
t_45 = P__.map P__.fromEnum (P__.show (
    (
      Product 1 <> Product 2 <> Product 3 <> Product 4 :: Product Int
      )
  ))

t_47 :: [P__.Int]  -- Product Int
t_47 = P__.map P__.fromEnum (P__.show (
    (
      mconcat [1,2,3,4] :: Product Int
      )
  ))

t_49 :: [P__.Int]  -- Product Int
t_49 = P__.map P__.fromEnum (P__.show (
    (
      mconcat [] :: Product Int
      )
  ))

