{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Functor.Compose of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Functor_Compose where

import qualified Prelude as P__
import Prelude
import Data.Functor.Compose


t_52 :: [P__.Int]  -- Compose Maybe [] Integer
t_52 = P__.map P__.fromEnum (P__.show (
    (
      fmap (subtract 1) (Compose (Just [1, 2, 3]))
      )
  ))

t_55 :: [P__.Int]  -- Compose Maybe [] Integer
t_55 = P__.map P__.fromEnum (P__.show (
    (
      Compose (Just [1, 2, 3]) <> Compose Nothing
      )
  ))

t_58 :: [P__.Int]  -- Compose Maybe [] [Char]
t_58 = P__.map P__.fromEnum (P__.show (
    (
      Compose (Just [(++ "World"), (++ "Haskell")]) <*> Compose (Just ["Hello, "])
      )
  ))

