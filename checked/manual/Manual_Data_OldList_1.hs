{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.OldList of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_OldList_1 where

import qualified Prelude as P__
import Prelude
import Data.Semigroup (Arg(..))
import GHC.Internal.Data.OldList


t_655 :: [P__.Int]  -- [Arg () String]
t_655 = P__.map P__.fromEnum (P__.show (
    (
      unionBy (/=) [Arg () "Saul"] [Arg () "Kim"]
      )
  ))

