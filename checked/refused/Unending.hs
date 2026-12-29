-- | Uses of an infinite list that the kit does not support; the tests of the
-- kind `taken` check them.
module Unending where

-- | Loops of GHC's library that get an infinite list and have no file in
-- checked/library for it.
big :: Int -> [Integer]
big n = take n (filter (> 10) [0 ..])

sums :: [Integer] -> [Integer]
sums xs = zipWith (+) xs [0 ..]

later :: Int -> [Integer]
later n = take n (drop 3 [0 ..])

fromTen :: Int -> [Integer]
fromTen n = take n (dropWhile (< 10) [0 ..])

tenth :: Integer
tenth = [0 ..] !! 10

-- | The file for `zip` supports an infinite list only as the second argument.
frontNumbers :: [a] -> [(Integer, a)]
frontNumbers xs = zip [0 ..] xs

-- | One loop of the library at a finite list and at an infinite one. If each
-- use is in a separate function, the kit supports both.
twoKinds :: Int -> [Int] -> [Int]
twoKinds n xs = take n xs ++ take n (repeat 0)
