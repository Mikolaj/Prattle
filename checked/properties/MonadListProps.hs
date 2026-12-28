-- | `>>=` of lists is associative, as Liquid Haskell proves: `associativity`,
-- see MonadListSides.hs.
module MonadListProps where

import MonadList
import MonadListSides
import Prelude hiding (return, (++), (>>=))
import Say

alike :: Eq a => List a -> List a -> Bool
alike Nil Nil = True
alike (Cons x xs) (Cons y ys) = x == y && alike xs ys
alike _ _ = False

-- not proved: the kit supports only the laws of `Ord` as a premise about the instance, and this claim needs `x == x` to be `True` for every value x; the theorem is associativity-both of proofs/monadlist, for all types, with no class constraint, and for f and g that return a finite list at each argument
p_associativity :: Eq c => List a -> (a -> List b) -> (b -> List c) -> Say
p_associativity x f g = is (alike (associativity_left x f g) (associativity_right x f g))
