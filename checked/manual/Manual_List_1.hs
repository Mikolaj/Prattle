{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.List of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_List_1 where

import qualified Prelude as P__
import GHC.Internal.Base
import Prelude (Num (..), Ord (..), Int, Double, odd, not, undefined)
import Control.DeepSeq (force)
import GHC.Internal.List


t_474 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_474 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      sum [1..10]
      )
  ))

t_476 :: [P__.Int]  -- Double
t_476 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      sum [4.1, 2.0, 1.7]
      )
  ))

endless_478 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
endless_478 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      sum [1..]
      )
  ))]

t_486 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_486 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      product []
      )
  ))

t_488 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_488 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      product [42]
      )
  ))

t_490 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_490 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      product [1..10]
      )
  ))

t_492 :: [P__.Int]  -- Double
t_492 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      product [4.1, 2.0, 1.7]
      )
  ))

endless_494 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
endless_494 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      product [1..]
      )
  ))]

t_511 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_511 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanl (+) 0 [1..4]
      )
  ))

t_514 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_514 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanl (+) 42 []
      )
  ))

t_517 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_517 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanl (-) 100 [1..4]
      )
  ))

t_520 :: [P__.Int]  -- [[Char]]
t_520 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanl (\reversedString nextChar -> nextChar : reversedString) "foo" ['a', 'b', 'c', 'd']
      )
  ))

t_523 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_523 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 10 (scanl (+) 0 [1..])
      )
  ))

t_526 :: [P__.Int]  -- [Char]
t_526 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 1 (scanl undefined 'a' undefined)
      )
  ))

t_565 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_565 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanl1 (+) [1..4]
      )
  ))

t_568 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_568 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanl1 (+) []
      )
  ))

t_571 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_571 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanl1 (-) [1..4]
      )
  ))

t_574 :: [P__.Int]  -- [Bool]
t_574 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanl1 (&&) [True, False, True, True]
      )
  ))

t_577 :: [P__.Int]  -- [Bool]
t_577 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanl1 (||) [False, False, True, True]
      )
  ))

t_580 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_580 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 10 (scanl1 (+) [1..])
      )
  ))

t_583 :: [P__.Int]  -- [Char]
t_583 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      take 1 (scanl1 undefined ('a' : undefined))
      )
  ))

t_677 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_677 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldr1 (+) [1..4]
      )
  ))

t_679 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_679 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldr1 (+) []
      )
  ))

t_681 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_681 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldr1 (-) [1..4]
      )
  ))

t_683 :: [P__.Int]  -- Bool
t_683 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldr1 (&&) [True, False, True, True]
      )
  ))

t_685 :: [P__.Int]  -- Bool
t_685 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      foldr1 (||) [False, False, True, True]
      )
  ))

endless_687 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
endless_687 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      force $ foldr1 (+) [1..]
      )
  ))]

t_703 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_703 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanr (+) 0 [1..4]
      )
  ))

t_706 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_706 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanr (+) 42 []
      )
  ))

t_709 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_709 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanr (-) 100 [1..4]
      )
  ))

t_712 :: [P__.Int]  -- [[Char]]
t_712 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanr (\nextChar reversedString -> nextChar : reversedString) "foo" ['a', 'b', 'c', 'd']
      )
  ))

endless_715 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
endless_715 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      force $ scanr (+) 0 [1..]
      )
  ))]

t_774 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_774 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanr1 (+) [1..4]
      )
  ))

t_777 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_777 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanr1 (+) []
      )
  ))

t_780 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_780 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanr1 (-) [1..4]
      )
  ))

t_783 :: [P__.Int]  -- [Bool]
t_783 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanr1 (&&) [True, False, True, True]
      )
  ))

t_786 :: [P__.Int]  -- [Bool]
t_786 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      scanr1 (||) [True, True, False, False]
      )
  ))

endless_789 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
endless_789 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      force $ scanr1 (+) [1..]
      )
  ))]

t_805 :: [P__.Int]  -- ()
t_805 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      maximum []
      )
  ))

t_807 :: [P__.Int]  -- GHC.Internal.Bignum.Integer.Integer
t_807 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      maximum [42]
      )
  ))

