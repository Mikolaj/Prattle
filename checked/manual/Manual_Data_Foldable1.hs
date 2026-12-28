{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Foldable1 of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Foldable1 where

import qualified Prelude as P__
import Prelude hiding (foldr1, foldl1, head, last, minimum, maximum)
import Data.List.NonEmpty (NonEmpty(..))
import Data.Monoid (Sum(..))
import Data.Functor.Identity
import Data.Foldable1


t_106 :: [P__.Int]  -- [Integer]
t_106 = P__.map P__.fromEnum (P__.show (
    (
      foldMap1 (:[]) (1 :| [2, 3, 4])
      )
  ))

t_117 :: [P__.Int]  -- Sum Integer
t_117 = P__.map P__.fromEnum (P__.show (
    (
      foldMap1' Sum (1 :| [2, 3, 4])
      )
  ))

t_126 :: [P__.Int]  -- NonEmpty Integer
t_126 = P__.map P__.fromEnum (P__.show (
    (
      toNonEmpty (Identity 2)
      )
  ))

t_141 :: [P__.Int]  -- Integer
t_141 = P__.map P__.fromEnum (P__.show (
    (
      maximum (32 :| [64, 8, 128, 16])
      )
  ))

t_156 :: [P__.Int]  -- Integer
t_156 = P__.map P__.fromEnum (P__.show (
    (
      minimum (32 :| [64, 8, 128, 16])
      )
  ))

t_165 :: [P__.Int]  -- Integer
t_165 = P__.map P__.fromEnum (P__.show (
    (
      head (1 :| [2, 3, 4])
      )
  ))

t_174 :: [P__.Int]  -- Integer
t_174 = P__.map P__.fromEnum (P__.show (
    (
      last (1 :| [2, 3, 4])
      )
  ))

t_328 :: [P__.Int]  -- String
t_328 = P__.map P__.fromEnum (P__.show (
    (
      intercalate1 ", " $ "hello" :| ["how", "are", "you"]
      )
  ))

t_331 :: [P__.Int]  -- String
t_331 = P__.map P__.fromEnum (P__.show (
    (
      intercalate1 ", " $ "hello" :| []
      )
  ))

t_334 :: [P__.Int]  -- String
t_334 = P__.map P__.fromEnum (P__.show (
    (
      intercalate1 mempty $ "I" :| ["Am", "Fine", "You?"]
      )
  ))

