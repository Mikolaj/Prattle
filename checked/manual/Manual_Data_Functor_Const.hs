{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Functor.Const of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Functor_Const where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Functor.Const


t_42 :: [P__.Int]  -- Const String [Char]
t_42 = P__.map P__.fromEnum (P__.show (
    (
      fmap (++ "World") (Const "Hello")
      )
  ))

t_50 :: [P__.Int]  -- Const [Integer] b
t_50 = P__.map P__.fromEnum (P__.show (
    (
      Const [1, 2, 3] <*> Const [4, 5, 6]
      )
  ))

