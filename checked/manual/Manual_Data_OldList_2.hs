{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.OldList of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_OldList_2 where

import qualified Prelude as P__
import Prelude
import Data.Semigroup(Arg(..))
import GHC.Internal.Data.OldList


t_626 :: [P__.Int]  -- [Arg () String]
t_626 = P__.map P__.fromEnum (P__.show (
    (
      union [Arg () "dog"] [Arg () "cow"]
      )
  ))

t_628 :: [P__.Int]  -- [Arg () String]
t_628 = P__.map P__.fromEnum (P__.show (
    (
      union [] [Arg () "dog", Arg () "cow"]
      )
  ))

t_634 :: [P__.Int]  -- [Char]
t_634 = P__.map P__.fromEnum (P__.show (
    (
      "coot" `union` "duck"
      )
  ))

t_636 :: [P__.Int]  -- [Char]
t_636 = P__.map P__.fromEnum (P__.show (
    (
      "duck" `union` "coot"
      )
  ))

t_641 :: [P__.Int]  -- [Integer]
t_641 = P__.map P__.fromEnum (P__.show (
    (
      [0, 2 ..] `union` [1, 3 ..]
      )
  ))

t_1603 :: [P__.Int]  -- [Arg String Integer]
t_1603 = P__.map P__.fromEnum (P__.show (
    (
      sort [Arg ":)" 0, Arg ":D" 0, Arg ":)" 1, Arg ":3" 0, Arg ":D" 1]
      )
  ))

