{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Proxy of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Proxy where

import qualified Prelude as P__
import GHC.Internal.Data.Void
import Prelude
import GHC.Internal.Data.Proxy


t_43 :: [P__.Int]  -- Proxy (Void, Int -> Int)
t_43 = P__.map P__.fromEnum (P__.show (
    (
      Proxy :: Proxy (Void, Int -> Int)
      )
  ))

t_48 :: [P__.Int]  -- Proxy Either
t_48 = P__.map P__.fromEnum (P__.show (
    (
      Proxy :: Proxy Either
      )
  ))

t_51 :: [P__.Int]  -- Proxy Functor
t_51 = P__.map P__.fromEnum (P__.show (
    (
      Proxy :: Proxy Functor
      )
  ))

t_54 :: [P__.Int]  -- forall {k} {complicatedStructure :: k}. Proxy complicatedStructure
t_54 = P__.map P__.fromEnum (P__.show (
    (
      Proxy :: Proxy complicatedStructure
      )
  ))

