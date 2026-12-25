-- | What `total` is for: for one number it is that number, and for two lists
-- joined it is the sum of both totals; these two determine one function. So
-- the order does not matter, and no number of the list is above the total.
module TotalProps where

import Numeric.Natural (Natural)
import Say
import Total (total)

noneAbove :: Natural -> [Natural] -> Bool
noneAbove _ [] = True
noneAbove m (x : xs) = x <= m && noneAbove m xs

p_ofOne :: Natural -> Say
p_ofOne x = is (total [x] == x)

p_ofJoined :: [Natural] -> [Natural] -> Say
p_ofJoined xs ys = is (total (xs ++ ys) == total xs + total ys)

p_anyOrder :: Natural -> [Natural] -> [Natural] -> Say
p_anyOrder x xs ys = is (total (xs ++ x : ys) == total (x : xs ++ ys))

p_noneAbove :: [Natural] -> Say
p_noneAbove xs = is (noneAbove (total xs) xs)
