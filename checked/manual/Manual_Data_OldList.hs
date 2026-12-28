{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.OldList of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_OldList where

import qualified Prelude as P__
import Prelude
import Data.Semigroup
import GHC.Internal.Data.OldList


t_673 :: [P__.Int]  -- [Arg () String]
t_673 = P__.map P__.fromEnum (P__.show (
    (
      intersect [Arg () "dog"] [Arg () "cow", Arg () "cat"]
      )
  ))

t_678 :: [P__.Int]  -- [Char]
t_678 = P__.map P__.fromEnum (P__.show (
    (
      "coot" `intersect` "heron"
      )
  ))

t_680 :: [P__.Int]  -- [Char]
t_680 = P__.map P__.fromEnum (P__.show (
    (
      "heron" `intersect` "coot"
      )
  ))

t_687 :: [P__.Int]  -- [Integer]
t_687 = P__.map P__.fromEnum (P__.take 16 (P__.show (
    (
      intersect [100..] [0..]
      )
  )))

endless_689 :: [P__.Int]  -- [Integer]
endless_689 = [P__.length (P__.show (
    (
      intersect [0] [1..]
      )
  ))]

endless_691 :: [P__.Int]  -- [Integer]
endless_691 = [P__.length (P__.show (
    (
      intersect [1..] [0]
      )
  ))]

t_693 :: [P__.Int]  -- [Integer]
t_693 = P__.map P__.fromEnum (P__.take 8 (P__.show (
    (
      intersect (cycle [1..3]) [2]
      )
  )))

