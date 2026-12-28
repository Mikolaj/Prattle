{-# LANGUAGE ExtendedDefaultRules #-}
-- The worked examples of GHC.Internal.Base of GHC's library, taken out of its documentation by a script, each as a binding; (c) The University of Glasgow and others, under the license in LICENSES/ghc-internal.txt.
module Manual_Base_4 where

import qualified Prelude as P__
import Prelude
import GHC.Internal.Num
import GHC.Internal.Base


io_1621 :: IO ()  -- IO [()]
io_1621 = (P__.>>= P__.print) (
    (
      some (putStr "la")
      )
  )

t_1624 :: [P__.Int]  -- Maybe [a]
t_1624 = P__.map P__.fromEnum (P__.show (
    (
      some Nothing
      )
  ))

endless_1627 :: [P__.Int]  -- Maybe [Integer]
endless_1627 = [P__.length (P__.show (
    (
      take 5 <$> some (Just 1)
      )
  ))]

io_1643 :: IO ()  -- IO [()]
io_1643 = (P__.>>= P__.print) (
    (
      many (putStr "la")
      )
  )

t_1646 :: [P__.Int]  -- Maybe [a]
t_1646 = P__.map P__.fromEnum (P__.show (
    (
      many Nothing
      )
  ))

endless_1649 :: [P__.Int]  -- Maybe [Integer]
endless_1649 = [P__.length (P__.show (
    (
      take 5 <$> many (Just 1)
      )
  ))]

t_1864 :: [P__.Int]  -- [Integer]
t_1864 = P__.map P__.fromEnum (P__.show (
    (
      map (+1) [1, 2, 3]
      )
  ))

t_1867 :: [P__.Int]  -- [Integer]
t_1867 = P__.map P__.fromEnum (P__.show (
    (
      map id [1, 2, 3]
      )
  ))

t_1870 :: [P__.Int]  -- [Integer]
t_1870 = P__.map P__.fromEnum (P__.show (
    (
      map (\n -> 3 * n + 1) [1, 2, 3]
      )
  ))

t_1957 :: [P__.Int]  -- [Integer]
t_1957 = P__.map P__.fromEnum (P__.show (
    (
      [1, 2, 3] ++ [4, 5, 6]
      )
  ))

t_1960 :: [P__.Int]  -- [Integer]
t_1960 = P__.map P__.fromEnum (P__.show (
    (
      [] ++ [1, 2, 3]
      )
  ))

t_1963 :: [P__.Int]  -- [Integer]
t_1963 = P__.map P__.fromEnum (P__.show (
    (
      [3, 2, 1] ++ []
      )
  ))

t_2082 :: [P__.Int]  -- Int
t_2082 = P__.map P__.fromEnum (P__.show (
    (
      length $ filter id [True, True, False, True]
      )
  ))

t_2085 :: [P__.Int]  -- Maybe Integer
t_2085 = P__.map P__.fromEnum (P__.show (
    (
      Just (Just 3) >>= id
      )
  ))

t_2128 :: [P__.Int]  -- Integer
t_2128 = P__.map P__.fromEnum (P__.show (
    (
      const 42 "hello"
      )
  ))

t_2131 :: [P__.Int]  -- [Integer]
t_2131 = P__.map P__.fromEnum (P__.show (
    (
      map (const 42) [0..3]
      )
  ))

t_2144 :: [P__.Int]  -- [Int]
t_2144 = P__.map P__.fromEnum (P__.show (
    (
      map ((*2) . length) [[], [0, 1, 2], [0]]
      )
  ))

t_2150 :: [P__.Int]  -- Integer
t_2150 = P__.map P__.fromEnum (P__.show (
    (
      let (...) = (.).(.) in ((*2)...(+)) 5 10
      )
  ))

t_2166 :: [P__.Int]  -- [Char]
t_2166 = P__.map P__.fromEnum (P__.show (
    (
      flip (++) "hello" "world"
      )
  ))

t_2169 :: [P__.Int]  -- String
t_2169 = P__.map P__.fromEnum (P__.show (
    (
      let (.>) = flip (.) in (+1) .> show $ 5
      )
  ))

t_2359 :: [P__.Int]  -- Int
t_2359 = P__.map P__.fromEnum (P__.show (
    (
      quotInt 10 2
      )
  ))

t_2362 :: [P__.Int]  -- Integer
t_2362 = P__.map P__.fromEnum (P__.show (
    (
      quot 10 2
      )
  ))

t_2372 :: [P__.Int]  -- Int
t_2372 = P__.map P__.fromEnum (P__.show (
    (
      remInt 3 2
      )
  ))

t_2375 :: [P__.Int]  -- Integer
t_2375 = P__.map P__.fromEnum (P__.show (
    (
      rem 3 2
      )
  ))

t_2383 :: [P__.Int]  -- Int
t_2383 = P__.map P__.fromEnum (P__.show (
    (
      10 `divInt` 2
      )
  ))

t_2386 :: [P__.Int]  -- Integer
t_2386 = P__.map P__.fromEnum (P__.show (
    (
      10 `div` 2
      )
  ))

t_2396 :: [P__.Int]  -- Int
t_2396 = P__.map P__.fromEnum (P__.show (
    (
      7 `modInt` 3
      )
  ))

t_2399 :: [P__.Int]  -- Integer
t_2399 = P__.map P__.fromEnum (P__.show (
    (
      7 `mod` 3
      )
  ))

t_2411 :: [P__.Int]  -- (Int, Int)
t_2411 = P__.map P__.fromEnum (P__.show (
    (
      quotRemInt 10 2
      )
  ))

t_2414 :: [P__.Int]  -- (Integer, Integer)
t_2414 = P__.map P__.fromEnum (P__.show (
    (
      quotRem 10 2
      )
  ))

t_2427 :: [P__.Int]  -- (Int, Int)
t_2427 = P__.map P__.fromEnum (P__.show (
    (
      divModInt 10 2
      )
  ))

t_2430 :: [P__.Int]  -- (Integer, Integer)
t_2430 = P__.map P__.fromEnum (P__.show (
    (
      divMod 10 2
      )
  ))

