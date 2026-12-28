{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Functor.Sum of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Functor_Sum where

import qualified Prelude as P__
import Prelude
import Data.Functor.Sum


t_38 :: [P__.Int]  -- Sum Maybe [] Int
t_38 = P__.map P__.fromEnum (P__.show (
    (
      fmap (+1) (InL (Just 1))  :: Sum Maybe [] Int
      )
  ))

t_41 :: [P__.Int]  -- Sum Maybe [] Int
t_41 = P__.map P__.fromEnum (P__.show (
    (
      fmap (+1) (InR [1, 2, 3]) :: Sum Maybe [] Int
      )
  ))

