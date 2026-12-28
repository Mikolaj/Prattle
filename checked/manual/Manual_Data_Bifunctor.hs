{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Bifunctor of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Bifunctor where

import qualified Prelude as P__
import Prelude
import Data.Char (toUpper)
import Data.Bifunctor


t_96 :: [P__.Int]  -- (Char, Integer)
t_96 = P__.map P__.fromEnum (P__.show (
    (
      bimap toUpper (+1) ('j', 3)
      )
  ))

t_99 :: [P__.Int]  -- Either Char Integer
t_99 = P__.map P__.fromEnum (P__.show (
    (
      bimap toUpper (+1) (Left 'j')
      )
  ))

t_102 :: [P__.Int]  -- Either Char Integer
t_102 = P__.map P__.fromEnum (P__.show (
    (
      bimap toUpper (+1) (Right 3)
      )
  ))

t_113 :: [P__.Int]  -- (Char, Integer)
t_113 = P__.map P__.fromEnum (P__.show (
    (
      first toUpper ('j', 3)
      )
  ))

t_116 :: [P__.Int]  -- Either Char c
t_116 = P__.map P__.fromEnum (P__.show (
    (
      first toUpper (Left 'j')
      )
  ))

t_127 :: [P__.Int]  -- (Char, Integer)
t_127 = P__.map P__.fromEnum (P__.show (
    (
      second (+1) ('j', 3)
      )
  ))

t_130 :: [P__.Int]  -- Either a Integer
t_130 = P__.map P__.fromEnum (P__.show (
    (
      second (+1) (Right 3)
      )
  ))

t_139 :: [P__.Int]  -- ()
t_139 = P__.map P__.fromEnum (P__.show (
    (
      first id (undefined :: (Int, Word)) `seq` ()
      )
  ))

t_141 :: [P__.Int]  -- ()
t_141 = P__.map P__.fromEnum (P__.show (
    (
      second id (undefined :: (Int, Word)) `seq` ()
      )
  ))

t_143 :: [P__.Int]  -- ()
t_143 = P__.map P__.fromEnum (P__.show (
    (
      id (errorWithoutStackTrace "error!" :: (Int, Word)) `seq` ()
      )
  ))

