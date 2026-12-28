-- | The two sides of two laws of `FoldrUniversal.hs` that Liquid Haskell proves
-- there, each as a function, so that a theorem can be about the Core of both:
-- `fuse_step :: h:(b -> c) -> f:(a -> b -> b) -> e:b -> g:(a -> c -> c) ->
-- thm:(x:a -> y:b -> { h (f x y) == g x (h y) }) -> x:a -> xs:L a`
-- ` -> { (compose h (foldr f e)) (C x xs) == g x ((compose h (foldr f e)) (xs))
-- }`
-- `foldrUniversal :: f:(a -> b -> b) -> h:(L a -> b) -> e:b -> ys:L a -> base:{
-- h Emp == e } -> step:(x:a -> xs:L a -> { h (C x xs) == f x (h xs) }) -> { h
-- ys == foldr f e ys }`
module FoldrUniversalSides where

import FoldrUniversal
import Prelude hiding (foldr)

-- | The fold comes first, so that the type variables have the same order as in
-- `foldr`.
fuse_step_left, fuse_step_right :: (a -> b -> b) -> (b -> c) -> b -> (a -> c -> c) -> a -> L a -> c
fuse_step_left f h e _ x xs = compose h (foldr f e) (C x xs)
fuse_step_right f h e g x xs = g x (compose h (foldr f e) xs)

foldrUniversal_left, foldrUniversal_right :: (a -> b -> b) -> (L a -> b) -> b -> L a -> b
foldrUniversal_left _ h _ ys = h ys
foldrUniversal_right f _ e ys = foldr f e ys
