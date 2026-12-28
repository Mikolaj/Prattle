{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Function of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Function where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Function


t_94 :: [P__.Int]  -- Int
t_94 = P__.map P__.fromEnum (P__.show (
    (
      ((+) `on` length) [1, 2, 3] [-1]
      )
  ))

t_97 :: [P__.Int]  -- (Integer, Integer)
t_97 = P__.map P__.fromEnum (P__.show (
    (
      ((,) `on` (*2)) 2 3
      )
  ))

t_161 :: [P__.Int]  -- String
t_161 = P__.map P__.fromEnum (P__.show (
    (
      5 & (+1) & show
      )
  ))

t_164 :: [P__.Int]  -- Double
t_164 = P__.map P__.fromEnum (P__.show (
    (
      sqrt $ [1 / n^2 | n <- [1..1000]] & sum & (*6)
      )
  ))

t_178 :: [P__.Int]  -- [Integer]
t_178 = P__.map P__.fromEnum (P__.show (
    (
      map (\x -> applyWhen (odd x) (*2) x) [1..10]
      )
  ))

t_181 :: [P__.Int]  -- [[Char]]
t_181 = P__.map P__.fromEnum (P__.show (
    (
      map (\x -> applyWhen (length x > 6) ((++ "...") . take 3) x) ["Hi!", "This is amazing", "Hope you're doing well today!", ":D"]
      )
  ))

