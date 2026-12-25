-- | Uses of loops of GHC's library that many functions of nofib need.
module Usual (summed, counted, upto, isYes) where

import Numeric.Natural (Natural)

summed :: [Natural] -> Natural
summed xs = foldr (\x n -> x + n) 0 xs

counted :: [Bool] -> Int
counted xs = length xs

upto :: Int -> [Int]
upto n = [1 .. n]

isYes :: String -> Bool
isYes "yes" = True
isYes _ = False
