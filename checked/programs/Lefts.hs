-- | Folds from the left whose value is evaluated at each step: `foldl'`, `sum`
-- and `product`; and local functions without a signature, which GHC makes
-- polymorphic.
module Lefts (digitsTyped, digitsLoose, addedUp, multiplied, sumAndCount) where
import Data.Word (Word8)
import Numeric.Natural (Natural)

-- | The number that a list of digits stands for, or that of all digits but the
-- first.
digitsTyped :: Bool -> [Word8] -> Natural
digitsTyped b xs = if b then number xs else number (drop 1 xs)
  where
    number :: [Word8] -> Natural
    number ys = foldl' (\n d -> n * 10 + fromIntegral d) 0 ys

-- | The same; `number` and `append` get dictionaries as arguments.
digitsLoose :: Bool -> [Word8] -> Natural
digitsLoose b xs = if b then number xs else number (drop 1 xs)
  where
    number ys = foldl' append 0 ys
    append n d = n * 10 + fromIntegral d

addedUp :: [Natural] -> Natural
addedUp xs = sum xs

multiplied :: [Int] -> Int
multiplied xs = product xs

sumAndCount :: [Natural] -> (Natural, Natural)
sumAndCount xs = foldl' (\(s, n) x -> (s + x, n + 1)) (0, 0) xs
