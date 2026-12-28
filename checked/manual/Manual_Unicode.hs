{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Unicode of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Unicode where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Ix ( index )
import GHC.Internal.Unicode


t_107 :: [P__.Int]  -- Int
t_107 = P__.map P__.fromEnum (P__.show (
    (
      index (OtherLetter,Control) FinalQuote
      )
  ))

t_109 :: [P__.Int]  -- Int
t_109 = P__.map P__.fromEnum (P__.show (
    (
      index (OtherLetter,Control) Format
      )
  ))

