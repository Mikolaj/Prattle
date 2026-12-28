{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.Bool of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Bool where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.Bool


t_47 :: [P__.Int]  -- String
t_47 = P__.map P__.fromEnum (P__.show (
    (
      bool "foo" "bar" True
      )
  ))

t_49 :: [P__.Int]  -- String
t_49 = P__.map P__.fromEnum (P__.show (
    (
      bool "foo" "bar" False
      )
  ))

t_56 :: [P__.Int]  -- Bool
t_56 = P__.map P__.fromEnum (P__.show (
  let
        p = True; f = "bar"; t = "foo"
  in
    (
      bool f t p == if p then t else f
      )
  ))

t_59 :: [P__.Int]  -- Bool
t_59 = P__.map P__.fromEnum (P__.show (
  let
        p = True; f = "bar"; t = "foo"
  in
  let
        p = False
  in
    (
      bool f t p == if p then t else f
      )
  ))

