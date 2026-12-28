{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Functor.Classes of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Functor_Classes where

import qualified Prelude as P__
import Prelude
import Data.Complex (Complex (..))
import GHC.Internal.Text.ParserCombinators.ReadPrec
import Data.Functor.Classes


t_622 :: [P__.Int]  -- Bool
t_622 = P__.map P__.fromEnum (P__.show (
    (
      eq2 ('x', True, "str") ('x', True, "str")
      )
  ))

t_632 :: [P__.Int]  -- Ordering
t_632 = P__.map P__.fromEnum (P__.show (
    (
      compare2 ('x', True, "aaa") ('x', True, "zzz")
      )
  ))

t_641 :: [P__.Int]  -- [((Char, Bool, Int), String)]
t_641 = P__.map P__.fromEnum (P__.show (
    (
      readPrec_to_S readPrec2 0 "('x', True, 2)" :: [((Char, Bool, Int), String)]
      )
  ))

t_658 :: [P__.Int]  -- String
t_658 = P__.map P__.fromEnum (P__.show (
    (
      showsPrec2 0 ('x', True, 2 :: Int) ""
      )
  ))

t_690 :: [P__.Int]  -- Bool
t_690 = P__.map P__.fromEnum (P__.show (
    (
      eq2 ('x', True, "str", 2) ('x', True, "str", 2 :: Int)
      )
  ))

t_701 :: [P__.Int]  -- Ordering
t_701 = P__.map P__.fromEnum (P__.show (
    (
      compare2 ('x', True, "str", 2) ('x', True, "str", 3 :: Int)
      )
  ))

t_712 :: [P__.Int]  -- [((Char, Bool, Int, Double), String)]
t_712 = P__.map P__.fromEnum (P__.show (
    (
      readPrec_to_S readPrec2 0 "('x', True, 2, 4.5)" :: [((Char, Bool, Int, Double), String)]
      )
  ))

t_731 :: [P__.Int]  -- String
t_731 = P__.map P__.fromEnum (P__.show (
    (
      showsPrec2 0 ('x', True, 2 :: Int, 4.5 :: Double) ""
      )
  ))

t_919 :: [P__.Int]  -- Bool
t_919 = P__.map P__.fromEnum (P__.show (
    (
      eq1 (1 :+ 2) (1 :+ 2)
      )
  ))

t_922 :: [P__.Int]  -- Bool
t_922 = P__.map P__.fromEnum (P__.show (
    (
      eq1 (1 :+ 2) (1 :+ 3)
      )
  ))

t_930 :: [P__.Int]  -- [(Complex Rational, String)]
t_930 = P__.map P__.fromEnum (P__.show (
    (
      readPrec_to_S readPrec1 0 "(2 % 3) :+ (3 % 4)" :: [(Complex Rational, String)]
      )
  ))

t_947 :: [P__.Int]  -- String
t_947 = P__.map P__.fromEnum (P__.show (
    (
      showsPrec1 0 (2 :+ 3) ""
      )
  ))

