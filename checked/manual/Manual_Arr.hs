{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Arr of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Arr where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Arr


t_244 :: [P__.Int]  -- Int
t_244 = P__.map P__.fromEnum (P__.show (
    (
      badSafeIndex 2 5
      )
  ))

