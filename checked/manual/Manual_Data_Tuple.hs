{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Tuple of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Tuple where

import qualified Prelude as P__
import Prelude hiding (curry, uncurry, fst, snd)
import GHC.Internal.Data.Tuple


t_47 :: [P__.Int]  -- Integer
t_47 = P__.map P__.fromEnum (P__.show (
    (
      curry fst 1 2
      )
  ))

t_56 :: [P__.Int]  -- Integer
t_56 = P__.map P__.fromEnum (P__.show (
    (
      uncurry (+) (1,2)
      )
  ))

t_59 :: [P__.Int]  -- String
t_59 = P__.map P__.fromEnum (P__.show (
    (
      uncurry ($) (show, 1)
      )
  ))

t_62 :: [P__.Int]  -- [Integer]
t_62 = P__.map P__.fromEnum (P__.show (
    (
      map (uncurry max) [(1,2), (3,4), (6,8)]
      )
  ))

