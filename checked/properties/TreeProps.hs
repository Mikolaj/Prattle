-- | What `insert` is for: a search tree stays a search tree, and has the new
-- key in addition to those that it had; and `size` counts the keys.
-- free up to 3: insert: any shape of the tree with the same keys in the same order; in a tree that is not a search tree the key may go anywhere, and a tree with the same key twice may lose one
module TreeProps where

import Numeric.Natural (Natural)
import Say
import Tree

keys :: Tree -> [Natural]
keys Leaf = []
keys (Node l x r) = keys l ++ x : keys r

rising :: [Natural] -> Bool
rising [] = True
rising (x : xs) = follows x xs && rising xs

follows :: Natural -> [Natural] -> Bool
follows _ [] = True
follows x (y : _) = x < y

has :: Natural -> [Natural] -> Bool
has _ [] = False
has y (x : xs) = y == x || has y xs

count :: [Natural] -> Natural
count [] = 0
count (_ : xs) = 1 + count xs

p_staysOrdered :: Natural -> Tree -> Say
p_staysOrdered x t = is (rising (keys t)) ==> is (rising (keys (insert x t)))

p_hasKeys :: Natural -> Natural -> Tree -> Say
p_hasKeys y x t = is (has y (keys (insert x t)) == (y == x || has y (keys t)))

p_sizeCounts :: Tree -> Say
p_sizeCounts t = is (size t == count (keys t))
