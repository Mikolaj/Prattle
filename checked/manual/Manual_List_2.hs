{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.List of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_List_2 where

import qualified Prelude as P__
import GHC.Internal.Base
import Prelude (Num (..), Ord (..), Int, Double, odd, not, undefined)
import Control.DeepSeq (force)
import GHC.Internal.List


t_809 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_809 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      maximum [55, -12, 7, 0, -89]
      )
  ))

endless_811 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
endless_811 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      maximum [1..]
      )
  ))]

t_832 :: [P__.Int]  -- ()
t_832 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      minimum []
      )
  ))

t_834 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_834 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      minimum [42]
      )
  ))

t_836 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_836 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      minimum [55, -12, 7, 0, -89]
      )
  ))

endless_838 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
endless_838 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      minimum [1..]
      )
  ))]

t_860 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_860 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 1 $ iterate undefined 42
      )
  ))

t_865 :: [P__.Int]  -- [Bool]
t_865 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 10 $ iterate not True
      )
  ))

t_868 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_868 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 10 $ iterate (+3) 42
      )
  ))

t_873 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_873 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 10 $ iterate id 1
      )
  ))

t_896 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_896 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 1 $ iterate' undefined 42
      )
  ))

t_921 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_921 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 10 $ repeat 17
      )
  ))

t_924 :: [P__.Int]  -- [a]
t_924 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      repeat undefined
      )
  ))

t_948 :: [P__.Int]  -- [Bool]
t_948 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      replicate 0 True
      )
  ))

t_951 :: [P__.Int]  -- [Bool]
t_951 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      replicate (-1) True
      )
  ))

t_954 :: [P__.Int]  -- [Bool]
t_954 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      replicate 4 True
      )
  ))

t_966 :: [P__.Int]  -- [a]
t_966 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      cycle []
      )
  ))

t_969 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_969 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 10 (cycle [42])
      )
  ))

t_972 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_972 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 10 (cycle [2, 5, 7])
      )
  ))

t_975 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_975 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 1 (cycle (42 : undefined))
      )
  ))

t_986 :: [P__.Int]  -- [a]
t_986 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      takeWhile (const False) undefined
      )
  ))

t_989 :: [P__.Int]  -- [a]
t_989 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      takeWhile (const False) (undefined : undefined)
      )
  ))

t_992 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_992 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 1 (takeWhile (const True) (1 : undefined))
      )
  ))

t_997 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_997 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      takeWhile (< 3) [1,2,3,4,1,2,3,4]
      )
  ))

t_1000 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1000 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      takeWhile (< 9) [1,2,3]
      )
  ))

t_1003 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1003 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      takeWhile (< 0) [1,2,3]
      )
  ))

t_1035 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1035 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      dropWhile (< 3) [1,2,3,4,5,1,2,3]
      )
  ))

t_1038 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1038 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      dropWhile (< 9) [1,2,3]
      )
  ))

t_1041 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1041 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      dropWhile (< 0) [1,2,3]
      )
  ))

t_1057 :: [P__.Int]  -- [a]
t_1057 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 0 undefined
      )
  ))

t_1059 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1059 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 2 (1 : 2 : undefined)
      )
  ))

t_1064 :: [P__.Int]  -- [Char]
t_1064 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 5 "Hello World!"
      )
  ))

t_1067 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1067 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 3 [1,2,3,4,5]
      )
  ))

t_1070 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1070 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 3 [1,2]
      )
  ))

t_1073 :: [P__.Int]  -- [a]
t_1073 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 3 []
      )
  ))

t_1076 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1076 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take (-1) [1,2]
      )
  ))

t_1079 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1079 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 0 [1,2]
      )
  ))

t_1136 :: [P__.Int]  -- [Char]
t_1136 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      drop 6 "Hello World!"
      )
  ))

t_1139 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1139 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      drop 3 [1,2,3,4,5]
      )
  ))

t_1142 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1142 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      drop 3 [1,2]
      )
  ))

