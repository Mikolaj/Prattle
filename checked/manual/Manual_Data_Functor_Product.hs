{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Functor.Product of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Functor_Product where

import qualified Prelude as P__
import Prelude
import Data.Functor.Product


t_41 :: [P__.Int]  -- Product [] Maybe Integer
t_41 = P__.map P__.fromEnum (P__.show (
    (
      fmap (+1) (Pair [1, 2, 3] (Just 0))
      )
  ))

t_44 :: [P__.Int]  -- Product [] (Either Char) Char
t_44 = P__.map P__.fromEnum (P__.show (
    (
      Pair "Hello, " (Left 'x') <> Pair "World" (Right 'y')
      )
  ))

