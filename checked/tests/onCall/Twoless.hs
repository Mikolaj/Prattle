-- | A function with a condition, called on the result of a call of it.
module Twoless (butTwo) where

butTwo :: [Int] -> [Int]
butTwo xs = init (init xs)
