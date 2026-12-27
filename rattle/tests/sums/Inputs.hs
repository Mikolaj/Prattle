-- | Inputs for the tests of `Sums`: `edges`, which are all tried; `input`,
-- which is generated; and `long n`, which has n bytes or slightly more and
-- gives a long output too.
module Inputs (kinds, edges, input, long, smaller) where

import Data.Word (Word8)
import Test.QuickCheck

-- | Puts the right check byte in front: only one in 256 random lists of bytes
-- has it.
right :: [Word8] -> [Word8]
right ds = sum (scanl1 (+) ds) : ds

edges :: [[Word8]]
edges = [[], [0], [1], [4, 1, 2], [5, 1, 2], [255, 255], [1, 255], right (replicate 70000 255)]

input :: Gen [Word8]
input = frequency
  [ (4, right <$> arbitrary), (2, arbitrary)
  , (1, (\ds k -> let i = right ds in map (+ k) (take 1 i) ++ drop 1 i) <$> arbitrary <*> choose (1, 255))
  , (1, right <$> (choose (1000, 200000) >>= \n -> vectorOf n arbitrary)) ]

smaller :: [Word8] -> [[Word8]]
smaller i = shrink i ++ [right ds | _ : rest <- [i], ds <- shrink rest]

kinds :: [Word8] -> ([Word8], Word8) -> [(String, Bool)]
kinds i _ = [("over 64 KiB", length i > 65536)]

long :: Int -> [Word8]
long n = right (replicate n 1)
