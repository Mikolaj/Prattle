{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.List of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_List_5 where

import qualified Prelude as P__
import GHC.Internal.Base
import Prelude (Num (..), Ord (..), Int, Double, odd, not, undefined)
import Control.DeepSeq (force)
import GHC.Internal.List


t_1860 :: [P__.Int]  -- [c]
t_1860 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
  let
        f = undefined
  in
    (
      zipWith f [] undefined
      )
  ))

t_1871 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1871 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
  let
        f = undefined
  in
    (
      zipWith (+) [1, 2, 3] [4, 5, 6]
      )
  ))

t_1874 :: [P__.Int]  -- [[Char]]
t_1874 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
  let
        f = undefined
  in
    (
      zipWith (++) ["hello ", "foo"] ["world!", "bar"]
      )
  ))

t_1906 :: [P__.Int]  -- [[Char]]
t_1906 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      zipWith3 (\x y z -> [x, y, z]) "123" "abc" "xyz"
      )
  ))

t_1909 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1909 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      zipWith3 (\x y z -> (x * y) + z) [1, 2, 3] [4, 5, 6] [7, 8, 9]
      )
  ))

t_1932 :: [P__.Int]  -- ([a], [b])
t_1932 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      unzip []
      )
  ))

t_1935 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [Char])
t_1935 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      unzip [(1, 'a'), (2, 'b')]
      )
  ))

t_1948 :: [P__.Int]  -- ([a], [b], [c])
t_1948 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      unzip3 []
      )
  ))

t_1951 :: [P__.Int]  -- ([GHC.Internal.Bignum.Integer.Integer], [Char], [Bool])
t_1951 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      unzip3 [(1, 'a', True), (2, 'b', False)]
      )
  ))

