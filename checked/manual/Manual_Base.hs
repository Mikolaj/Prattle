{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Base of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Base where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Num


t_2088 :: [P__.Int]  -- Integer
t_2088 = P__.map P__.fromEnum (P__.show (
    (
      foldr id 0 [(^3), (*5), (+2)]
      )
  ))

t_2147 :: [P__.Int]  -- Integer
t_2147 = P__.map P__.fromEnum (P__.show (
    (
      foldr (.) id [(+1), (*3), (^3)] 2
      )
  ))

