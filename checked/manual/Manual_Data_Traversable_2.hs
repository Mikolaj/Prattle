{-# LANGUAGE ExtendedDefaultRules, ExplicitForAll, TupleSections #-}
-- The worked examples of Data.Traversable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Traversable_2 where

import qualified Prelude as P__
import Prelude
import Data.Maybe
import Data.Either
import qualified Data.List as List
import Data.Traversable


t_953 :: [P__.Int]  -- [(String, Integer)]
t_953 = P__.map P__.fromEnum (P__.show (
    (
      [("f1",), ("f2",), ("f3",)] <*> [1,2]
      )
  ))

