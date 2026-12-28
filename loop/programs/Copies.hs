-- | Types that contain themselves: two that contain each other through lists,
-- pairs and `Maybe`; one at a growing argument; one with a type variable,
-- inside a list of itself; and one that is used at two types.
module Copies where

import Numeric.Natural (Natural)

data Expr = Num Natural | Block [Stmt] | Pair (Expr, Expr)

data Stmt = Skip | Do Expr (Maybe Stmt)

first :: Expr -> Expr
first (Block (Do e _ : _)) = e
first (Pair (a, _)) = a
first e = e

other :: Stmt -> Stmt
other (Do _ (Just s)) = s
other s = s

data Growing a = Flat a | Pairs (Growing (Maybe a))

levels :: Growing a -> Natural
levels (Flat _) = 0
levels (Pairs n) = levels n + 1

data Rose a = Rose a [Rose a]

total :: Rose Natural -> Natural
total (Rose n rs) = n + sum (map total rs)

data Tree a = Tip | Bin (Tree a) a (Tree a)

leavesOf :: Tree Natural -> Natural
leavesOf Tip = 1
leavesOf (Bin l _ r) = leavesOf l + leavesOf r

holds :: Tree Bool -> Bool
holds Tip = False
holds (Bin l b r) = b || holds l || holds r

-- | A recursive type that contains itself inside a `Maybe` and inside a pair.
data Chain = Link Natural (Maybe Chain) | Fork (Chain, Chain)

lengthOf :: Chain -> Natural
lengthOf (Link _ Nothing) = 1
lengthOf (Link _ (Just c)) = 1 + lengthOf c
lengthOf (Fork (a, b)) = lengthOf a + lengthOf b
