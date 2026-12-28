{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Functor of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Functor where

import qualified Prelude as P__
import Prelude hiding ((<$>))


t_176 :: [P__.Int]  -- ([String], [String])
t_176 = P__.map P__.fromEnum (P__.show (
    (
      unzip [("I", "love"), ("really", "haskell")]
      )
  ))

