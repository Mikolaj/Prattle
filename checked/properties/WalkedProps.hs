-- | What 'Walked' should do, stated as equations that a wrong version does not
-- satisfy.
module WalkedProps where

import Numeric.Natural (Natural)
import Say
import Walked

-- not proved: not started yet
p_totalOfLeaf :: Natural -> Say
p_totalOfLeaf n = is (total (Leaf (n + 1)) == Just (n + 1))

-- | If a leaf has 0, wherever it is, there is no result.
-- not proved: not started yet
p_totalOfZero :: [Natural] -> [Natural] -> Say
p_totalOfZero xs ys = is (total (Node [Node (map Leaf (xs ++ 0 : ys))]) == Nothing)

-- refuted, which no test shows: it does not hold for 2^63 elements or more, where the `Int` that `length` returns is negative and `fromIntegral` of it throws; no test can have that many
p_totalOfParts :: [Natural] -> [Natural] -> Say
p_totalOfParts xs ys = is (total (Node [node xs, node ys]) == Just (sum xs + sum ys + fromIntegral (length xs + length ys)))
  where node = Node . map (Leaf . (+ 1))

-- | The leaves of a tree, from the left.
leaves :: Tree -> [Natural]
leaves (Leaf n) = [n]
leaves (Node ts) = concatMap leaves ts

-- | For a tree of any shape, without using a length.
-- not proved: not attempted yet
p_totalOfLeaves :: Tree -> Say
p_totalOfLeaves t = case total t of
  Just n -> is (n == sum (leaves t)) /\ is (notElem 0 (leaves t))
  Nothing -> is (elem 0 (leaves t))
