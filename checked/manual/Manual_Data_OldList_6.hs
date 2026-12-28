{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.OldList of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_OldList_6 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.OldList


t_2058 :: [P__.Int]  -- String
t_2058 = P__.map P__.fromEnum (P__.show (
    (
      unwords (words "foo\nbar")
      )
  ))

t_2063 :: [P__.Int]  -- String
t_2063 = P__.map P__.fromEnum (P__.show (
    (
      unwords ["Lorem", "ipsum", "dolor"]
      )
  ))

t_2066 :: [P__.Int]  -- String
t_2066 = P__.map P__.fromEnum (P__.show (
    (
      unwords ["foo", "bar", "", "baz"]
      )
  ))

