{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Text.ParserCombinators.ReadP of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Text_ParserCombinators_ReadP where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Text.ParserCombinators.ReadP


t_448 :: [P__.Int]  -- [(Char, String)]
t_448 = P__.map P__.fromEnum (P__.show (
    (
      readP_to_S get []
      )
  ))

