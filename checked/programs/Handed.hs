-- | Functions that are passed on. One passes itself to another function, which
-- in turn is passed on with fewer arguments than it takes. A lambda is passed
-- in a call that gets its last argument by `$`, so that the expression before
-- the `$` is passed on too; it needs no separate plain function.
module Handed (thinned, times, climb, stairs) where
import Numeric.Natural (Natural)

thinned :: Natural -> Maybe Natural
thinned x = if x < 2 then Just x else times (x `mod` 3) thinned (x `div` 2)

-- | Applies a function so many times, if each application has a result.
times :: Natural -> (Natural -> Maybe Natural) -> Natural -> Maybe Natural
times 0 _ = Just
times n f = after f (times (n - 1) f)

after :: (Natural -> Maybe Natural) -> (Natural -> Maybe Natural) -> Natural -> Maybe Natural
after f g x = case f x of { Nothing -> Nothing; Just y -> g y }

-- | So many numbers, each made from the one before it, in front of a list.
climb :: (Natural -> Natural) -> Natural -> Natural -> [Natural] -> [Natural]
climb next n x ns = if n == 0 then ns else x : climb next (n - 1) (next x) ns

stairs :: Natural -> Natural -> [Natural] -> [Natural]
stairs high n ns = climb (\x -> x + high) n high $ ns
