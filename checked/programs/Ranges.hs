-- | Steps, lines and columns, by the loops of GHC's library.
module Ranges where

import Data.List (nub, transpose)

-- | From the first number to the last, in steps of the difference of the first
-- two.
stepped :: Int -> Int -> Int -> [Int]
stepped a b c = [a, b .. c]

joinedBy :: Int -> [Int] -> Int
joinedBy z xs = if null xs then z else foldr1 (\x r -> x - r) xs

distinct :: [Int] -> [Int]
distinct xs = nub xs

below :: Int -> [Int] -> ([Int], [Int])
below n xs = span (< n) xs

rows :: String -> [String]
rows s = lines s

text :: [String] -> String
text ls = unlines ls

columns :: [[Int]] -> [[Int]]
columns xss = transpose xss
