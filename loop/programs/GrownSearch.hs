-- | A search that keeps many versions of one map alive. A grid is coloured with
-- three colours at least cost, one cell at a time, and the best few of the
-- open states are kept, each with a map from a cell to the colours that it
-- may still have, as bits.
module GrownSearch where

import Data.Bits (bit, clearBit, testBit)
import Data.List (sortOn)
import GrownTree (Map (..), find, insertWith, toList)

-- | The cells on the right and below.
neighbours :: Int -> Int -> [Int]
neighbours side p = [p + 1 | p `mod` side < side - 1] ++ [p + side | p + side < side * side]

-- | Removes a colour from a cell; returns no map if the cell has no colour
-- left.
forbid :: Int -> Maybe Map -> Int -> Maybe Map
forbid _ Nothing _ = Nothing
forbid c (Just m) q = case find q m of
  Nothing -> Just m
  Just allowed
    | not (testBit allowed c) -> Just m
    | clearBit allowed c == 0 -> Nothing
    | otherwise -> Just (insertWith const q (clearBit allowed c) m)

-- | The cost so far, and what is still allowed.
data Open = Open Int Map

children :: Int -> Int -> Open -> [Open]
children side p (Open cost m) = case find p m of
  Nothing -> []
  Just allowed ->
    [ Open (cost + (p * 7 + c * 5) `mod` 11) m'
    | c <- [0 .. 2], testBit allowed c
    , Just m' <- [foldl (forbid c) (Just (insertWith const p (bit c) m)) (neighbours side p)]
    ]

best :: Int -> [Open] -> [Open]
best width = take width . sortOn (\(Open cost _) -> cost)

start :: Int -> Map
start side = foldl (\m p -> insertWith const p 7 m) Tip [0 .. side * side - 1]

digest :: [(Int, Int)] -> Int
digest = foldl (\h (k, v) -> (h * 31 + k * v) `mod` 1000000007) 7

-- | How many states are left at the end, and a number computed from their costs
-- and maps.
colouring :: Int -> Int -> (Int, Int)
colouring side width = (length final, foldl (\h (Open cost m) -> (h * 31 + cost + digest (toList m)) `mod` 1000000007) 7 final)
  where
    final = foldl (\open p -> best width (concatMap (children side p) open)) [Open 0 (start side)] [0 .. side * side - 1]

-- | At sizes for which it finishes soon: the time grows with the area and with
-- the width.
smallColouring :: Int -> Int -> (Int, Int)
smallColouring side width = colouring (side `mod` 5) (width `mod` 8)
