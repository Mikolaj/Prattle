-- | A recursion through `traverse` on a list of parts, and one through `foldr`.
module Walked (Tree (..), total) where
import Numeric.Natural (Natural)

data Tree = Leaf Natural | Node [Tree]

-- | The sum of the leaves, if none of them is 0.
total :: Tree -> Maybe Natural
total (Leaf n) = if n == 0 then Nothing else Just n
total (Node ts) = do { ns <- traverse total ts; pure (foldr (+) 0 ns) }
