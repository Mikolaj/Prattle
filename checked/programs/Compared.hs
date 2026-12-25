-- | A function with a class constraint, and one whose type is a newtype of a
-- function: for these compare.sh supplies a dictionary and a selector.
module Compared (alike, first_, Step (..)) where
import Numeric.Natural (Natural)
newtype Step a = Step {run :: [Natural] -> Maybe (a, [Natural])}
alike :: Eq a => a -> a -> a -> Bool
alike x y z = x == y && y == z
first_ :: Step Natural
first_ = Step (\i -> case i of { [] -> Nothing; x : r -> Just (x, r) })
