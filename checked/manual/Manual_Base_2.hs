{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Base of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Base_2 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Num
import Data.List.NonEmpty (NonEmpty (..))
import GHC.Internal.Base


t_601 :: [P__.Int]  -- String
t_601 = P__.map P__.fromEnum (P__.show (
    (
      sconcat $ "Hello" :| [" ", "Haskell", "!"]
      )
  ))

t_604 :: [P__.Int]  -- Maybe [Integer]
t_604 = P__.map P__.fromEnum (P__.show (
    (
      sconcat $ Just [1, 2, 3] :| [Nothing, Just [4, 5, 6]]
      )
  ))

t_607 :: [P__.Int]  -- Either Integer Integer
t_607 = P__.map P__.fromEnum (P__.show (
    (
      sconcat $ Left 1 :| [Right 2, Left 3, Right 4]
      )
  ))

