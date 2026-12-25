-- Loops of the library that are reached through a method of a known instance:
-- `foldr` at two types in `joined`, `length` at two types in `lengths`.
module Folds (allTrue, joined, thereAll, lengths) where
import Numeric.Natural (Natural)
allTrue :: [Bool] -> Bool
allTrue xs = and xs
joined :: [[Natural]] -> [Natural]
joined xs = concat xs
thereAll :: [Maybe Natural] -> Maybe [Natural]
thereAll xs = sequence xs
lengths :: [Bool] -> [Natural] -> Natural
lengths xs ys = count xs + count ys where count zs = fromIntegral (length zs)
