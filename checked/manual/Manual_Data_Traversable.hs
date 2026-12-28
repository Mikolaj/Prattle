{-# LANGUAGE ExtendedDefaultRules, ExplicitForAll, TupleSections, ScopedTypeVariables #-}
-- The worked examples of Data.Traversable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Traversable where

import qualified Prelude as P__
import Prelude
import Data.Maybe
import Data.Either
import qualified Data.List as List
import Control.Applicative (ZipList(..))
import Data.Coerce (coerce)
import Data.Traversable


t_1020 :: [P__.Int]  -- [[Integer]]
t_1020 = P__.map P__.fromEnum (P__.show (
    (
      let
          transpose :: forall a. [[a]] -> [[a]]
          transpose = coerce (sequenceA :: [ZipList a] -> ZipList [a])
      in transpose [[1,2,3],[4..],[7..]]
      )
  ))

