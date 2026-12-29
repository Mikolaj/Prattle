-- | Functions that take a part of an infinite list.
module Endless where

import Numeric.Natural (Natural)

copies :: Int -> a -> [a]
copies n x = take n (repeat x)

threeX :: String
threeX = replicate 3 'x'

iterates :: Int -> (a -> a) -> a -> [a]
iterates n f x = take n (iterate f x)

numbered :: [a] -> [(a, Integer)]
numbered xs = zip xs (iterate (+ 1) 0)

powersBelow :: Integer -> [Integer]
powersBelow n = takeWhile (< n) (iterate (* 2) 1)

padded :: Int -> String -> String
padded n s = take n (s ++ repeat ' ')

-- | A list that contains itself.
powers :: Int -> [Integer]
powers n = take n xs
  where xs = 1 : map (* 2) xs

circled :: Int -> [a] -> [a]
circled n xs = take n (cycle xs)

from :: Int -> Integer -> [Integer]
from n m = take n [m ..]

naturals :: Int -> Natural -> [Natural]
naturals n m = take n [m ..]

stepping :: Int -> Integer -> Integer -> [Integer]
stepping n a b = take n [a, b ..]

-- | An infinite list that the program itself makes, and a function of the
-- program that searches such a list.
countFrom :: Integer -> [Integer]
countFrom n = n : countFrom (n + 1)

firstAbove :: Integer -> [Integer] -> Integer
firstAbove n [] = n
firstAbove n (x : xs) = if n < x then x else firstAbove n xs

above :: Integer -> Integer
above n = firstAbove n (countFrom 0)
