{-# LANGUAGE GHC2024 #-}
-- | Paying items out of a sum. It is small, and has a subtraction under a
-- guard.
module Pay (change, pay, paid) where

import Numeric.Natural (Natural)

-- | What is left of a sum after an item, 0 where the item is larger.
change :: Natural -> Natural -> Natural
change s p = if p <= s then s - p else 0

-- | What is left after the items, which are taken in order: each one is paid if
-- the rest is enough for it.
pay :: Natural -> [Natural] -> Natural
pay s [] = s
pay s (p : ps)
  | p <= s = pay (s - p) ps
  | otherwise = pay s ps

-- | The answer is always the same, but there is one only where the item can be
-- paid: the conversion is evaluated, and its result is not used.
paid :: Natural -> Natural -> Natural
paid s p = let !_rest = fromIntegral (s - p) :: Int in 1
