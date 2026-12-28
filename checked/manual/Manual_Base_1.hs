{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Base of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Base_1 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Num
import Data.Char
import GHC.Internal.Text.ParserCombinators.ReadP
import GHC.Internal.Base


t_1181 :: [P__.Int]  -- [(String, String)]
t_1181 = P__.map P__.fromEnum (P__.show (
  let
        p = string "my name is " *> munch1 isAlpha <* eof
  in
    (
      readP_to_S p "my name is Simon"
      )
  ))

