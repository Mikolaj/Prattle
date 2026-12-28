{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Data.OldList of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Data_OldList_5 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Data.OldList


t_1397 :: [P__.Int]  -- [[Integer]]
t_1397 = P__.map P__.fromEnum (P__.show (
    (
      groupBy (>) [1, 3, 5, 1, 4, 2, 6, 5, 4]
      )
  ))

t_1400 :: [P__.Int]  -- [[Bool]]
t_1400 = P__.map P__.fromEnum (P__.show (
    (
      groupBy (const not) [True, False, True, False, False, False, True]
      )
  ))

t_1423 :: [P__.Int]  -- [[Char]]
t_1423 = P__.map P__.fromEnum (P__.show (
    (
      inits "abc"
      )
  ))

t_1426 :: [P__.Int]  -- [[a]]
t_1426 = P__.map P__.fromEnum (P__.show (
    (
      inits []
      )
  ))

t_1431 :: [P__.Int]  -- [[Integer]]
t_1431 = P__.map P__.fromEnum (P__.show (
    (
      take 5 $ inits [1..]
      )
  ))

t_1449 :: [P__.Int]  -- [[a]]
t_1449 = P__.map P__.fromEnum (P__.show (
    (
      tails undefined
      )
  ))

t_1452 :: [P__.Int]  -- [[Integer]]
t_1452 = P__.map P__.fromEnum (P__.show (
    (
      drop 1 (tails [undefined, 1, 2])
      )
  ))

t_1457 :: [P__.Int]  -- [[Char]]
t_1457 = P__.map P__.fromEnum (P__.show (
    (
      tails "abc"
      )
  ))

t_1460 :: [P__.Int]  -- [[Integer]]
t_1460 = P__.map P__.fromEnum (P__.show (
    (
      tails [1, 2, 3]
      )
  ))

t_1463 :: [P__.Int]  -- [[a]]
t_1463 = P__.map P__.fromEnum (P__.show (
    (
      tails []
      )
  ))

t_1479 :: [P__.Int]  -- [[a]]
t_1479 = P__.map P__.fromEnum (P__.show (
    (
      take 1 (subsequences undefined)
      )
  ))

t_1481 :: [P__.Int]  -- [[Char]]
t_1481 = P__.map P__.fromEnum (P__.show (
    (
      take 2 (subsequences ('a' : undefined))
      )
  ))

t_1486 :: [P__.Int]  -- [[Char]]
t_1486 = P__.map P__.fromEnum (P__.show (
    (
      subsequences "abc"
      )
  ))

t_1491 :: [P__.Int]  -- [[Char]]
t_1491 = P__.map P__.fromEnum (P__.show (
    (
      take 8 $ subsequences ['a'..]
      )
  ))

t_1522 :: [P__.Int]  -- [[Char]]
t_1522 = P__.map P__.fromEnum (P__.show (
    (
      permutations "abc"
      )
  ))

t_1525 :: [P__.Int]  -- [[Integer]]
t_1525 = P__.map P__.fromEnum (P__.show (
    (
      permutations [1, 2]
      )
  ))

t_1528 :: [P__.Int]  -- [[a]]
t_1528 = P__.map P__.fromEnum (P__.show (
    (
      permutations []
      )
  ))

t_1533 :: [P__.Int]  -- [[Char]]
t_1533 = P__.map P__.fromEnum (P__.show (
    (
      take 6 $ map (take 3) $ permutations ['a'..]
      )
  ))

t_1596 :: [P__.Int]  -- [Integer]
t_1596 = P__.map P__.fromEnum (P__.show (
    (
      sort [1,6,4,3,2,5]
      )
  ))

t_1599 :: [P__.Int]  -- [Char]
t_1599 = P__.map P__.fromEnum (P__.show (
    (
      sort "haskell"
      )
  ))

t_1617 :: [P__.Int]  -- [(Integer, String)]
t_1617 = P__.map P__.fromEnum (P__.show (
    (
      sortBy (\(a,_) (b,_) -> compare a b) [(2, "world"), (4, "!"), (1, "Hello")]
      )
  ))

t_1843 :: [P__.Int]  -- [(Integer, String)]
t_1843 = P__.map P__.fromEnum (P__.show (
    (
      sortOn fst [(2, "world"), (4, "!"), (1, "Hello")]
      )
  ))

t_1874 :: [P__.Int]  -- [Bool]
t_1874 = P__.map P__.fromEnum (P__.show (
    (
      singleton True
      )
  ))

t_1877 :: [P__.Int]  -- [[Integer]]
t_1877 = P__.map P__.fromEnum (P__.show (
    (
      singleton [1, 2, 3]
      )
  ))

t_1880 :: [P__.Int]  -- [Char]
t_1880 = P__.map P__.fromEnum (P__.show (
    (
      singleton 'c'
      )
  ))

t_1909 :: [P__.Int]  -- [Char]
t_1909 = P__.map P__.fromEnum (P__.show (
    (
      take 1 (unfoldr (\x -> Just (x, undefined)) 'a')
      )
  ))

t_1914 :: [P__.Int]  -- [Integer]
t_1914 = P__.map P__.fromEnum (P__.show (
    (
      unfoldr (\b -> if b == 0 then Nothing else Just (b, b-1)) 10
      )
  ))

t_1917 :: [P__.Int]  -- [Integer]
t_1917 = P__.map P__.fromEnum (P__.show (
    (
      take 10 $ unfoldr (\(x, y) -> Just (x, (y, x + y))) (0, 1)
      )
  ))

t_1969 :: [P__.Int]  -- [String]
t_1969 = P__.map P__.fromEnum (P__.show (
    (
      lines ""           -- empty input contains no lines
      )
  ))

t_1972 :: [P__.Int]  -- [String]
t_1972 = P__.map P__.fromEnum (P__.show (
    (
      lines "\n"         -- single empty line
      )
  ))

t_1975 :: [P__.Int]  -- [String]
t_1975 = P__.map P__.fromEnum (P__.show (
    (
      lines "one"        -- single unterminated line
      )
  ))

t_1978 :: [P__.Int]  -- [String]
t_1978 = P__.map P__.fromEnum (P__.show (
    (
      lines "one\n"      -- single non-empty line
      )
  ))

t_1981 :: [P__.Int]  -- [String]
t_1981 = P__.map P__.fromEnum (P__.show (
    (
      lines "one\n\n"    -- second line is empty
      )
  ))

t_1984 :: [P__.Int]  -- [String]
t_1984 = P__.map P__.fromEnum (P__.show (
    (
      lines "one\ntwo"   -- second line is unterminated
      )
  ))

t_1987 :: [P__.Int]  -- [String]
t_1987 = P__.map P__.fromEnum (P__.show (
    (
      lines "one\ntwo\n" -- two non-empty lines
      )
  ))

t_2007 :: [P__.Int]  -- String
t_2007 = P__.map P__.fromEnum (P__.show (
    (
      unlines ["Hello", "World", "!"]
      )
  ))

t_2012 :: [P__.Int]  -- String
t_2012 = P__.map P__.fromEnum (P__.show (
    (
      unlines . lines $ "foo\nbar"
      )
  ))

t_2026 :: [P__.Int]  -- [String]
t_2026 = P__.map P__.fromEnum (P__.show (
    (
      words "Lorem ipsum\ndolor"
      )
  ))

t_2029 :: [P__.Int]  -- [String]
t_2029 = P__.map P__.fromEnum (P__.show (
    (
      words " foo bar "
      )
  ))

t_2056 :: [P__.Int]  -- [String]
t_2056 = P__.map P__.fromEnum (P__.show (
    (
      words (unwords [" "])
      )
  ))

