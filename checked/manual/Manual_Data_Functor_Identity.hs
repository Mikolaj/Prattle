{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Functor.Identity of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Functor_Identity where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Functor.Identity


t_58 :: [P__.Int]  -- Identity Integer
t_58 = P__.map P__.fromEnum (P__.show (
    (
      fmap (+1) (Identity 0)
      )
  ))

t_61 :: [P__.Int]  -- Identity [Integer]
t_61 = P__.map P__.fromEnum (P__.show (
    (
      Identity [1, 2, 3] <> Identity [4, 5, 6]
      )
  ))

