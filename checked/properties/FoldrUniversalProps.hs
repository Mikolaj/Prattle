-- | When a function is a fold, and how a function is fused into one,
-- as Liquid Haskell proves: `foldrUniversal` and `fuse_step`, see
-- FoldrUniversalSides.hs.
-- The premises there are about all x, y and xs. A property requires them only
-- at the places that the claim needs.
-- no answer: foldr: no small input gives a short value within the time limit, since one of its arguments is a function
module FoldrUniversalProps where

import FoldrUniversal
import FoldrUniversalSides
import Prelude hiding (foldr)
import Say

-- not proved: the theorem is fuse_step-both of proofs/fusestep, for all types and all functions with a value at each argument; here the results are of type `Bool`, so that the premise is met often
p_fuse_step :: (a -> b -> b) -> (b -> Bool) -> b -> (a -> Bool -> Bool) -> a -> L a -> Say
p_fuse_step f h e g x xs = is (h (f x y) == g x (h y)) ==> is (fuse_step_left f h e g x xs == fuse_step_right f h e g x xs)
  where y = foldr f e xs

-- | Whether h satisfies the equation of the fold at each element of the list.
steps :: (a -> Bool -> Bool) -> (L a -> Bool) -> L a -> Bool
steps _ _ Emp = True
steps f h (C x xs) = h (C x xs) == f x (h xs) && steps f h xs

-- not proved: the theorem is foldrUniversal-both of proofs/foldruniversal, for all types and all functions with a value at each argument; here the results are of type `Bool`, so that `==` is equality
p_foldrUniversal :: (a -> Bool -> Bool) -> (L a -> Bool) -> Bool -> L a -> Say
p_foldrUniversal f h e ys = is (h Emp == e && steps f h ys) ==> is (foldrUniversal_left f h e ys == foldrUniversal_right f h e ys)
