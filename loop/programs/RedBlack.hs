-- | Insertion into a red-black tree with any order, with patterns three
-- constructors deep, and the same at `Natural`.
module RedBlack where

import Numeric.Natural (Natural)

data Colour = Red | Black

data Tree a = Empty | Node Colour (Tree a) a (Tree a)

balance :: Colour -> Tree a -> a -> Tree a -> Tree a
balance Black (Node Red (Node Red a x b) y c) z d = Node Red (Node Black a x b) y (Node Black c z d)
balance Black (Node Red a x (Node Red b y c)) z d = Node Red (Node Black a x b) y (Node Black c z d)
balance Black a x (Node Red (Node Red b y c) z d) = Node Red (Node Black a x b) y (Node Black c z d)
balance Black a x (Node Red b y (Node Red c z d)) = Node Red (Node Black a x b) y (Node Black c z d)
balance c l x r = Node c l x r

blacken :: Tree a -> Tree a
blacken (Node _ l x r) = Node Black l x r
blacken Empty = Empty

insertAny :: Ord a => a -> Tree a -> Tree a
insertAny x t = blacken (go t)
  where
    go Empty = Node Red Empty x Empty
    go (Node c l y r) = case compare x y of { LT -> balance c (go l) y r; EQ -> Node c l x r; GT -> balance c l y (go r) }

insert :: Natural -> Tree Natural -> Tree Natural
insert x t = blacken (within x t)

within :: Natural -> Tree Natural -> Tree Natural
within x Empty = Node Red Empty x Empty
within x (Node c l y r) = case compare x y of { LT -> balance c (within x l) y r; EQ -> Node c l x r; GT -> balance c l y (within x r) }

member :: Natural -> Tree Natural -> Bool
member _ Empty = False
member x (Node _ l y r) = case compare x y of { LT -> member x l; EQ -> True; GT -> member x r }

toList :: Tree a -> [a]
toList Empty = []
toList (Node _ l x r) = toList l ++ (x : toList r)
