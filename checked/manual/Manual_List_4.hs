{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.List of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_List_4 where

import qualified Prelude as P__
import GHC.Internal.Base
import Prelude (Num (..), Ord (..), Int, Double, odd, not, undefined)
import Control.DeepSeq (force)
import GHC.Internal.List


endless_1421 :: [P__.Int]  -- Bool
endless_1421 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      any (> 3) [0, -1..]
      )
  ))]

t_1442 :: [P__.Int]  -- Bool
t_1442 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      all (> 3) []
      )
  ))

t_1445 :: [P__.Int]  -- Bool
t_1445 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      all (> 3) [1,2]
      )
  ))

t_1448 :: [P__.Int]  -- Bool
t_1448 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      all (> 3) [1,2,3,4,5]
      )
  ))

t_1451 :: [P__.Int]  -- Bool
t_1451 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      all (> 3) [1..]
      )
  ))

endless_1454 :: [P__.Int]  -- Bool
endless_1454 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      all (> 3) [4..]
      )
  ))]

t_1474 :: [P__.Int]  -- Bool
t_1474 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      3 `elem` []
      )
  ))

t_1477 :: [P__.Int]  -- Bool
t_1477 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      3 `elem` [1,2]
      )
  ))

t_1480 :: [P__.Int]  -- Bool
t_1480 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      3 `elem` [1,2,3,4,5]
      )
  ))

t_1483 :: [P__.Int]  -- Bool
t_1483 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      3 `elem` [1..]
      )
  ))

endless_1486 :: [P__.Int]  -- Bool
endless_1486 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      3 `elem` [4..]
      )
  ))]

t_1501 :: [P__.Int]  -- Bool
t_1501 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      3 `notElem` []
      )
  ))

t_1504 :: [P__.Int]  -- Bool
t_1504 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      3 `notElem` [1,2]
      )
  ))

t_1507 :: [P__.Int]  -- Bool
t_1507 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      3 `notElem` [1,2,3,4,5]
      )
  ))

t_1510 :: [P__.Int]  -- Bool
t_1510 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      3 `notElem` [1..]
      )
  ))

endless_1513 :: [P__.Int]  -- Bool
endless_1513 = [P__.length (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      3 `notElem` [4..]
      )
  ))]

t_1530 :: [P__.Int]  -- Maybe b
t_1530 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      lookup 2 []
      )
  ))

t_1533 :: [P__.Int]  -- Maybe String
t_1533 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      lookup 2 [(1, "first")]
      )
  ))

t_1536 :: [P__.Int]  -- Maybe String
t_1536 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      lookup 2 [(1, "first"), (2, "second"), (3, "third")]
      )
  ))

t_1556 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1556 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      concatMap (\i -> [-i,i]) []
      )
  ))

t_1559 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1559 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      concatMap (\i -> [-i, i]) [1, 2, 3]
      )
  ))

t_1562 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1562 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      concatMap (replicate 3) [0, 2, 4]
      )
  ))

t_1579 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1579 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      concat [[1,2,3], [4,5], [6], []]
      )
  ))

t_1582 :: [P__.Int]  -- [a]
t_1582 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      concat []
      )
  ))

t_1585 :: [P__.Int]  -- [GHC.Internal.Bignum.Integer.Integer]
t_1585 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      concat [[42]]
      )
  ))

t_1609 :: [P__.Int]  -- Char
t_1609 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      ['a', 'b', 'c'] !! 0
      )
  ))

t_1612 :: [P__.Int]  -- Char
t_1612 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      ['a', 'b', 'c'] !! 2
      )
  ))

t_1615 :: [P__.Int]  -- Char
t_1615 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      ['a', 'b', 'c'] !! 3
      )
  ))

t_1618 :: [P__.Int]  -- Char
t_1618 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      ['a', 'b', 'c'] !! (-1)
      )
  ))

t_1650 :: [P__.Int]  -- Maybe Char
t_1650 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      ['a', 'b', 'c'] !? 0
      )
  ))

t_1653 :: [P__.Int]  -- Maybe Char
t_1653 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      ['a', 'b', 'c'] !? 2
      )
  ))

t_1656 :: [P__.Int]  -- Maybe Char
t_1656 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      ['a', 'b', 'c'] !? 3
      )
  ))

t_1659 :: [P__.Int]  -- Maybe Char
t_1659 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      ['a', 'b', 'c'] !? (-1)
      )
  ))

t_1782 :: [P__.Int]  -- [(a, b)]
t_1782 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      zip [] undefined
      )
  ))

t_1784 :: [P__.Int]  -- [(a, b)]
t_1784 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      zip undefined []
      )
  ))

t_1793 :: [P__.Int]  -- [(GHC.Internal.Bignum.Integer.Integer, Char)]
t_1793 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      zip [1, 2, 3] ['a', 'b', 'c']
      )
  ))

t_1799 :: [P__.Int]  -- [(GHC.Internal.Bignum.Integer.Integer, Char)]
t_1799 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      zip [1] ['a', 'b']
      )
  ))

t_1802 :: [P__.Int]  -- [(GHC.Internal.Bignum.Integer.Integer, Char)]
t_1802 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      zip [1, 2] ['a']
      )
  ))

t_1805 :: [P__.Int]  -- [(a, GHC.Internal.Bignum.Integer.Integer)]
t_1805 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      zip [] [1..]
      )
  ))

t_1808 :: [P__.Int]  -- [(GHC.Internal.Bignum.Integer.Integer, b)]
t_1808 = P__.map P__.fromEnum (P__.show (
  let
        or  = foldr (||) False
  in
  let
        and = foldr (&&) True
  in
    (
      zip [1..] []
      )
  ))

