-- | `++` is associative, as Liquid Haskell proves: `assocP`, see
-- AppendAssocSides.hs.
module AppendAssocProps where

import AppendAssocSides
import Say

-- not proved: the kit supports only the laws of `Ord` as a premise about the instance, and this claim needs `x == x` to be `True` for every value x; the theorem is assocP-both of proofs/appendassoc, for all types and with no class constraint
p_assocP :: Eq a => [a] -> [a] -> [a] -> Say
p_assocP xs ys zs = is (assocP_left xs ys zs == assocP_right xs ys zs)
