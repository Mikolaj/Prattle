{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of Data.Bifoldable of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_Bifoldable_2 where

import qualified Prelude as P__
import Prelude
import Data.Char
import GHC.Internal.Data.Monoid (Product (..), Sum (..))
import Data.Bifoldable

data BiList a b = BiList [a] [b]
instance Bifoldable BiList where bifoldr f g z (BiList as bs) = foldr f (foldr g z bs) as

t_805 :: [P__.Int]  -- Bool
t_805 = P__.map P__.fromEnum (P__.show (
    (
      biand (BiList [] [])
      )
  ))

t_810 :: [P__.Int]  -- Bool
t_810 = P__.map P__.fromEnum (P__.show (
    (
      biand (BiList [True, True, False, True] (repeat True))
      )
  ))

t_839 :: [P__.Int]  -- Bool
t_839 = P__.map P__.fromEnum (P__.show (
    (
      bior (True, False)
      )
  ))

t_842 :: [P__.Int]  -- Bool
t_842 = P__.map P__.fromEnum (P__.show (
    (
      bior (False, False)
      )
  ))

t_845 :: [P__.Int]  -- Bool
t_845 = P__.map P__.fromEnum (P__.show (
    (
      bior (Left True)
      )
  ))

t_850 :: [P__.Int]  -- Bool
t_850 = P__.map P__.fromEnum (P__.show (
    (
      bior (BiList [] [])
      )
  ))

t_855 :: [P__.Int]  -- Bool
t_855 = P__.map P__.fromEnum (P__.show (
    (
      bior (BiList [False, False, True, False] (repeat False))
      )
  ))

t_883 :: [P__.Int]  -- Bool
t_883 = P__.map P__.fromEnum (P__.show (
    (
      biany even isDigit (27, 't')
      )
  ))

t_886 :: [P__.Int]  -- Bool
t_886 = P__.map P__.fromEnum (P__.show (
    (
      biany even isDigit (27, '8')
      )
  ))

t_889 :: [P__.Int]  -- Bool
t_889 = P__.map P__.fromEnum (P__.show (
    (
      biany even isDigit (26, 't')
      )
  ))

t_892 :: [P__.Int]  -- Bool
t_892 = P__.map P__.fromEnum (P__.show (
    (
      biany even isDigit (Left 27)
      )
  ))

t_895 :: [P__.Int]  -- Bool
t_895 = P__.map P__.fromEnum (P__.show (
    (
      biany even isDigit (Left 26)
      )
  ))

t_898 :: [P__.Int]  -- Bool
t_898 = P__.map P__.fromEnum (P__.show (
    (
      biany even isDigit (BiList [27, 53] ['t', '8'])
      )
  ))

t_903 :: [P__.Int]  -- Bool
t_903 = P__.map P__.fromEnum (P__.show (
    (
      biany even isDigit (BiList [] [])
      )
  ))

t_917 :: [P__.Int]  -- Bool
t_917 = P__.map P__.fromEnum (P__.show (
    (
      biall even isDigit (27, 't')
      )
  ))

t_920 :: [P__.Int]  -- Bool
t_920 = P__.map P__.fromEnum (P__.show (
    (
      biall even isDigit (26, '8')
      )
  ))

t_923 :: [P__.Int]  -- Bool
t_923 = P__.map P__.fromEnum (P__.show (
    (
      biall even isDigit (Left 27)
      )
  ))

t_926 :: [P__.Int]  -- Bool
t_926 = P__.map P__.fromEnum (P__.show (
    (
      biall even isDigit (Left 26)
      )
  ))

t_929 :: [P__.Int]  -- Bool
t_929 = P__.map P__.fromEnum (P__.show (
    (
      biall even isDigit (BiList [26, 52] ['3', '8'])
      )
  ))

t_934 :: [P__.Int]  -- Bool
t_934 = P__.map P__.fromEnum (P__.show (
    (
      biall even isDigit (BiList [] [])
      )
  ))

t_949 :: [P__.Int]  -- Integer
t_949 = P__.map P__.fromEnum (P__.show (
    (
      bimaximumBy compare (42, 17)
      )
  ))

t_952 :: [P__.Int]  -- Integer
t_952 = P__.map P__.fromEnum (P__.show (
    (
      bimaximumBy compare (Left 17)
      )
  ))

t_955 :: [P__.Int]  -- Integer
t_955 = P__.map P__.fromEnum (P__.show (
    (
      bimaximumBy compare (BiList [42, 17, 23] [-5, 18])
      )
  ))

t_960 :: [P__.Int]  -- ()
t_960 = P__.map P__.fromEnum (P__.show (
    (
      bimaximumBy compare (BiList [] [])
      )
  ))

t_979 :: [P__.Int]  -- Integer
t_979 = P__.map P__.fromEnum (P__.show (
    (
      biminimumBy compare (42, 17)
      )
  ))

t_982 :: [P__.Int]  -- Integer
t_982 = P__.map P__.fromEnum (P__.show (
    (
      biminimumBy compare (Left 17)
      )
  ))

t_985 :: [P__.Int]  -- Integer
t_985 = P__.map P__.fromEnum (P__.show (
    (
      biminimumBy compare (BiList [42, 17, 23] [-5, 18])
      )
  ))

t_990 :: [P__.Int]  -- ()
t_990 = P__.map P__.fromEnum (P__.show (
    (
      biminimumBy compare (BiList [] [])
      )
  ))

t_1007 :: [P__.Int]  -- Bool
t_1007 = P__.map P__.fromEnum (P__.show (
    (
      binotElem 42 (17, 42)
      )
  ))

t_1010 :: [P__.Int]  -- Bool
t_1010 = P__.map P__.fromEnum (P__.show (
    (
      binotElem 42 (17, 43)
      )
  ))

t_1013 :: [P__.Int]  -- Bool
t_1013 = P__.map P__.fromEnum (P__.show (
    (
      binotElem 42 (Left 42)
      )
  ))

t_1016 :: [P__.Int]  -- Bool
t_1016 = P__.map P__.fromEnum (P__.show (
    (
      binotElem 42 (Right 13)
      )
  ))

t_1019 :: [P__.Int]  -- Bool
t_1019 = P__.map P__.fromEnum (P__.show (
    (
      binotElem 42 (BiList [1..5] [1..100])
      )
  ))

t_1022 :: [P__.Int]  -- Bool
t_1022 = P__.map P__.fromEnum (P__.show (
    (
      binotElem 42 (BiList [1..5] [1..41])
      )
  ))

t_1037 :: [P__.Int]  -- Maybe Integer
t_1037 = P__.map P__.fromEnum (P__.show (
    (
      bifind even (27, 53)
      )
  ))

t_1040 :: [P__.Int]  -- Maybe Integer
t_1040 = P__.map P__.fromEnum (P__.show (
    (
      bifind even (27, 52)
      )
  ))

t_1043 :: [P__.Int]  -- Maybe Integer
t_1043 = P__.map P__.fromEnum (P__.show (
    (
      bifind even (26, 52)
      )
  ))

t_1048 :: [P__.Int]  -- Maybe Integer
t_1048 = P__.map P__.fromEnum (P__.show (
    (
      bifind even (BiList [] [])
      )
  ))

