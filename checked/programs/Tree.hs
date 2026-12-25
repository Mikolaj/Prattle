module Tree (Tree (..), size, insert) where

import Numeric.Natural

data Tree = Leaf | Node Tree Natural Tree

size :: Tree -> Natural
size Leaf = 0
size (Node l _ r) = size l + 1 + size r

insert :: Natural -> Tree -> Tree
insert x Leaf = Node Leaf x Leaf
insert x t@(Node l y r)
  | x < y = Node (insert x l) y r
  | y < x = Node l y (insert x r)
  | otherwise = t
