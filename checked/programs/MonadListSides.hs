-- | The two sides of a law of `MonadList.hs` that Liquid Haskell proves there,
-- each as a function, so that a theorem can be about the Core of both:
-- `associativity :: x:List a -> f:(a -> List a) -> g:(a -> List a) -> { (x >>=
-- f) >>= g = x >>= (\r:a -> f r >>= g) }`, here for f and g between any types
module MonadListSides where

import MonadList
import Prelude hiding (return, (++), (>>=))

-- | `>>=` again: the kit has one entry for a function at a place, so its second
-- use there, at other types, has a different name.
andThen :: List b -> (b -> List c) -> List c
andThen y g = y >>= g

associativity_left, associativity_right :: List a -> (a -> List b) -> (b -> List c) -> List c
associativity_left x f g = (x >>= f) `andThen` g
associativity_right x f g = x >>= (\r -> f r `andThen` g)
