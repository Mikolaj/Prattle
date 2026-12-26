{-# LANGUAGE MagicHash #-}
-- | Functions whose theorems hold under a condition on GHC, which
-- `checked/prove.sh` prints, and one whose theorem has no such condition.
module Marked where

import Data.Map qualified as Map
import GHC.Exts (Int (..), chr#, gtChar#, isTrue#)
import Numeric.Natural (Natural)

key :: Natural
key = 3

-- | `lookup` and `singleton` of the package containers do not make the
-- comparison that `insert` makes.
only :: Natural -> Maybe Natural
only x = Map.lookup key (Map.singleton key x)

-- | `insert` compares the new value and the new key with the old ones, as
-- objects in memory, before it builds another tree.
replaced :: Natural -> Natural -> Maybe Natural
replaced old new = Map.lookup key (Map.insert key new (Map.singleton key old))

-- | There is no character above the number 0x10FFFF, so GHC assumes that this
-- test is false and leaves it out. The machine performs it.
above :: Int -> Bool
above (I# n) = isTrue# (gtChar# (chr# n) '\1114111'#)
