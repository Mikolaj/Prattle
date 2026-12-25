-- | Data types of many kinds, for the printer of shapes.
module Kinds where

import Numeric.Natural (Natural)

data Sign = Minus | Nil | Plus deriving (Eq, Ord)
data Pair a = Pair a a | Single a
data Shape = Circle Int | Rect Int Integer | Many [(Pair Int, Maybe Sign)] | Rule (Int -> Sign) | Empty
data Rec = Leaf | Node Rec Natural Rec
newtype Wrap = Wrap (Pair Shape)
data Tight = Tight !Int

make :: Sign -> Shape -> Pair a -> (a, Shape, Ordering) -> Either Int Bool -> Wrap -> a
make _ _ (Pair x _) _ _ _ = x
make _ _ (Single x) _ _ _ = x

leaf :: Rec -> Natural
leaf _ = 1

tight :: Tight -> Int
tight _ = 1
