-- | Functions that look as if the kit did not support them, but it does.
module Taken where

import GHC.Stack (HasCallStack)
import Numeric.Natural (Natural)

-- | A call stack is an argument.
stacked :: HasCallStack => Natural -> Natural
stacked n = if n == 0 then error "none" else n - 1

-- | A function that is passed on and throws at one argument.
shares :: [Natural] -> [Natural]
shares xs = map (\x -> 10 `quot` x) xs

-- | A class with a method that returns a type that contains itself.
data Tree = Leaf | Node Tree Natural Tree

class Grown a where
  grown :: a -> Tree

instance Grown Natural where
  grown n = Node Leaf n Leaf

isLeaf :: Grown a => a -> Bool
isLeaf x = case grown x of
  Leaf -> True
  Node _ _ _ -> False

-- | A function with a local loop that gets one of its two arguments: Walk.hs
-- has the same caller with both.
walk :: (Int -> Int) -> Int -> [Int]
walk step from = go from
  where
    go x = let y = step x in if 0 <= y && y < 100 then y : go y else []

sevens :: Int -> [Int]
sevens = walk (\x -> x + 7)

-- | A data type whose argument is a function type.
data Box a = Empty | Box a

boxed :: Box (Natural -> Natural) -> Natural -> Natural
boxed Empty n = n
boxed (Box f) n = f n

maybeApply :: Maybe (Natural -> Natural) -> Natural -> Natural
maybeApply Nothing n = n
maybeApply (Just f) n = f n

-- | Polymorphic functions that use each other at types with variables.
seconds :: [(a, b)] -> [b]
seconds [] = []
seconds ((_, y) : r) = y : seconds r

doubled :: [a] -> [(a, a)]
doubled [] = []
doubled (x : r) = (x, x) : doubled r

there :: [a] -> [a]
there xs = seconds (doubled xs)

-- | The bound of an `Int` inside a `Maybe` inside a type that contains itself.
data Sums = Sum (Maybe Int) | Fork Sums Sums

most :: Sums -> Int
most (Sum Nothing) = 0
most (Sum (Just n)) = if n <= 9223372036854775807 then n else error "no Int is so large"
most (Fork l r) = if most l < most r then most r else most l
