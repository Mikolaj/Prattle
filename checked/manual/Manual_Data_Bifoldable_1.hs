{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Bifoldable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Bifoldable_1 where

import qualified Prelude as P__
import Prelude
import Data.Char
import GHC.Internal.Data.Monoid (Product (..), Sum (..))
import Data.Bifoldable

data BiList a b = BiList [a] [b]
instance Bifoldable BiList where bifoldr f g z (BiList as bs) = foldr f (foldr g z bs) as

t_560 :: [P__.Int]  -- Bool
t_560 = P__.map P__.fromEnum (P__.show (
    (
      binull (BiList [] [])
      )
  ))

t_573 :: [P__.Int]  -- Int
t_573 = P__.map P__.fromEnum (P__.show (
    (
      bilength (True, 42)
      )
  ))

t_576 :: [P__.Int]  -- Int
t_576 = P__.map P__.fromEnum (P__.show (
    (
      bilength (Right 42)
      )
  ))

t_579 :: [P__.Int]  -- Int
t_579 = P__.map P__.fromEnum (P__.show (
    (
      bilength (BiList [1,2,3] [4,5])
      )
  ))

t_582 :: [P__.Int]  -- Int
t_582 = P__.map P__.fromEnum (P__.show (
    (
      bilength (BiList [] [])
      )
  ))

t_602 :: [P__.Int]  -- Bool
t_602 = P__.map P__.fromEnum (P__.show (
    (
      bielem 42 (17, 42)
      )
  ))

t_605 :: [P__.Int]  -- Bool
t_605 = P__.map P__.fromEnum (P__.show (
    (
      bielem 42 (17, 43)
      )
  ))

t_608 :: [P__.Int]  -- Bool
t_608 = P__.map P__.fromEnum (P__.show (
    (
      bielem 42 (Left 42)
      )
  ))

t_611 :: [P__.Int]  -- Bool
t_611 = P__.map P__.fromEnum (P__.show (
    (
      bielem 42 (Right 13)
      )
  ))

t_614 :: [P__.Int]  -- Bool
t_614 = P__.map P__.fromEnum (P__.show (
    (
      bielem 42 (BiList [1..5] [1..100])
      )
  ))

t_617 :: [P__.Int]  -- Bool
t_617 = P__.map P__.fromEnum (P__.show (
    (
      bielem 42 (BiList [1..5] [1..41])
      )
  ))

t_630 :: [P__.Int]  -- [Integer]
t_630 = P__.map P__.fromEnum (P__.show (
    (
      biconcat ([1, 2, 3], [4, 5])
      )
  ))

t_633 :: [P__.Int]  -- [Integer]
t_633 = P__.map P__.fromEnum (P__.show (
    (
      biconcat (Left [1, 2, 3])
      )
  ))

t_636 :: [P__.Int]  -- [Integer]
t_636 = P__.map P__.fromEnum (P__.show (
    (
      biconcat (BiList [[1, 2, 3, 4, 5], [6, 7, 8]] [[9]])
      )
  ))

t_655 :: [P__.Int]  -- Integer
t_655 = P__.map P__.fromEnum (P__.show (
    (
      bimaximum (42, 17)
      )
  ))

t_658 :: [P__.Int]  -- Integer
t_658 = P__.map P__.fromEnum (P__.show (
    (
      bimaximum (Right 42)
      )
  ))

t_661 :: [P__.Int]  -- Integer
t_661 = P__.map P__.fromEnum (P__.show (
    (
      bimaximum (BiList [13, 29, 4] [18, 1, 7])
      )
  ))

t_664 :: [P__.Int]  -- Integer
t_664 = P__.map P__.fromEnum (P__.show (
    (
      bimaximum (BiList [13, 29, 4] [])
      )
  ))

t_669 :: [P__.Int]  -- ()
t_669 = P__.map P__.fromEnum (P__.show (
    (
      bimaximum (BiList [] [])
      )
  ))

t_691 :: [P__.Int]  -- Integer
t_691 = P__.map P__.fromEnum (P__.show (
    (
      biminimum (42, 17)
      )
  ))

t_694 :: [P__.Int]  -- Integer
t_694 = P__.map P__.fromEnum (P__.show (
    (
      biminimum (Right 42)
      )
  ))

t_697 :: [P__.Int]  -- Integer
t_697 = P__.map P__.fromEnum (P__.show (
    (
      biminimum (BiList [13, 29, 4] [18, 1, 7])
      )
  ))

t_700 :: [P__.Int]  -- Integer
t_700 = P__.map P__.fromEnum (P__.show (
    (
      biminimum (BiList [13, 29, 4] [])
      )
  ))

t_705 :: [P__.Int]  -- ()
t_705 = P__.map P__.fromEnum (P__.show (
    (
      biminimum (BiList [] [])
      )
  ))

t_721 :: [P__.Int]  -- Integer
t_721 = P__.map P__.fromEnum (P__.show (
    (
      bisum (42, 17)
      )
  ))

t_724 :: [P__.Int]  -- Integer
t_724 = P__.map P__.fromEnum (P__.show (
    (
      bisum (Right 42)
      )
  ))

t_727 :: [P__.Int]  -- Integer
t_727 = P__.map P__.fromEnum (P__.show (
    (
      bisum (BiList [13, 29, 4] [18, 1, 7])
      )
  ))

t_730 :: [P__.Int]  -- Integer
t_730 = P__.map P__.fromEnum (P__.show (
    (
      bisum (BiList [13, 29, 4] [])
      )
  ))

t_733 :: [P__.Int]  -- Integer
t_733 = P__.map P__.fromEnum (P__.show (
    (
      bisum (BiList [] [])
      )
  ))

t_747 :: [P__.Int]  -- Integer
t_747 = P__.map P__.fromEnum (P__.show (
    (
      biproduct (42, 17)
      )
  ))

t_750 :: [P__.Int]  -- Integer
t_750 = P__.map P__.fromEnum (P__.show (
    (
      biproduct (Right 42)
      )
  ))

t_753 :: [P__.Int]  -- Integer
t_753 = P__.map P__.fromEnum (P__.show (
    (
      biproduct (BiList [13, 29, 4] [18, 1, 7])
      )
  ))

t_756 :: [P__.Int]  -- Integer
t_756 = P__.map P__.fromEnum (P__.show (
    (
      biproduct (BiList [13, 29, 4] [])
      )
  ))

t_759 :: [P__.Int]  -- Integer
t_759 = P__.map P__.fromEnum (P__.show (
    (
      biproduct (BiList [] [])
      )
  ))

t_773 :: [P__.Int]  -- [Int]
t_773 = P__.map P__.fromEnum (P__.show (
    (
      biconcatMap (take 3) (fmap digitToInt) ([1..], "89")
      )
  ))

t_776 :: [P__.Int]  -- [Int]
t_776 = P__.map P__.fromEnum (P__.show (
    (
      biconcatMap (take 3) (fmap digitToInt) (Left [1..])
      )
  ))

t_779 :: [P__.Int]  -- [Int]
t_779 = P__.map P__.fromEnum (P__.show (
    (
      biconcatMap (take 3) (fmap digitToInt) (Right "89")
      )
  ))

t_794 :: [P__.Int]  -- Bool
t_794 = P__.map P__.fromEnum (P__.show (
    (
      biand (True, False)
      )
  ))

t_797 :: [P__.Int]  -- Bool
t_797 = P__.map P__.fromEnum (P__.show (
    (
      biand (True, True)
      )
  ))

t_800 :: [P__.Int]  -- Bool
t_800 = P__.map P__.fromEnum (P__.show (
    (
      biand (Left True)
      )
  ))

