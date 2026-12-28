-- | append :: y:a -> l:RBT a -> r:RBTN a {(bh l)} -> RBTN a {(bh l)}, where an
-- `RBT a` meets `isBH` and an `RBTN a n` also has the black height n.
-- free up to 137: append: the property is about the black height only, not about the elements or about red nodes; the result for two trees of different heights
module RBTree_heightProps where

import Numeric.Natural (Natural)
import RBTree_height
import Say

-- | The measure `bh`, which is not a program in Liquid Haskell. Its numbers are
-- those of the logic, without a bound.
bh :: RBTree a -> Natural
bh Leaf = 0
bh (Node c _ l _) = case c of { R -> bh l; B -> bh l + 1 }

isBH :: RBTree a -> Bool
isBH Leaf = True
isBH (Node _ _ l r) = isBH l && isBH r && bh l == bh r

-- | The claim is evaluated only under a test, since `append` throws at some
-- trees that do not meet the premise.
p_append :: a -> RBTree a -> RBTree a -> Say
p_append y l r = is met ==> is (if met then isBH (append y l r) && bh (append y l r) == bh l else True)
  where met = isBH l && isBH r && bh l == bh r
