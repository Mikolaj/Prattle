-- | A function that passes itself to another function, which is in turn passed
-- on with fewer arguments than it has.
module Handed (thinned, times) where
import Numeric.Natural (Natural)

thinned :: Natural -> Maybe Natural
thinned x = if x < 2 then Just x else times (x `mod` 3) thinned (x `div` 2)

-- | Applies a function so many times, if each application has a result.
times :: Natural -> (Natural -> Maybe Natural) -> Natural -> Maybe Natural
times 0 _ = Just
times n f = after f (times (n - 1) f)

after :: (Natural -> Maybe Natural) -> (Natural -> Maybe Natural) -> Natural -> Maybe Natural
after f g x = case f x of { Nothing -> Nothing; Just y -> g y }
