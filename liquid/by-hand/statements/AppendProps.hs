-- of: right liquidhaskell tests/pos/RBTree_height.hs append
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | append :: y:a -> l:RBT a -> r:RBTN a {bh l} -> RBTN a {bh l}
module AppendProps where

import RBTree_height
import Say

-- | The measures `bh` and `isBH` of the module, which are not Haskell functions
-- there.
bh :: RBTree a -> Int
bh Leaf = 0
bh (Node c _ l _) = bh l + (if c == R then 0 else 1)

isBH :: RBTree a -> Bool
isBH Leaf = True
isBH (Node _ _ l r) = isBH l && isBH r && bh l == bh r

p_append :: a -> RBTree a -> RBTree a -> Say
p_append y l r = is (isBH l) /\ is (isBH r) /\ is (bh l == bh r) ==> good l (append y l r)

good :: RBTree a -> RBTree a -> Say
good l t = is (isBH t) /\ is (bh t == bh l)

-- | The same at trees that are built to meet the premise: with a given height,
-- colours from a list, and all keys 0.
p_appendMade :: Bool -> Bool -> [Bool] -> [Bool] -> Say
p_appendMade tall taller cs ds = good l (append (0 :: Int) l (fst (made height ds)))
  where
    l = fst (made height cs)
    height = (if tall then 1 else 0) + (if taller then 1 else 0) :: Int

-- | A red root over two trees of the same height, or a black one over two trees
-- with a height smaller by one; at most as many red nodes in a row as the
-- list has.
made :: Int -> [Bool] -> (RBTree Int, [Bool])
made n cs = case cs of
  True : rest -> two R n rest
  _ | n == 0 -> (Leaf, drop 1 cs)
    | otherwise -> two B (n - 1) (drop 1 cs)
  where two c m rest = case made m rest of (a, left) -> case made m left of (b, end) -> (Node c 0 a b, end)
