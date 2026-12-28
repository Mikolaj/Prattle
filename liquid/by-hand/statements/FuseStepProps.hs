-- of: right liquidhaskell tests/benchmarks/popl18/ple/pos/FoldrUniversal.hs fuse_step
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | For all functions h, f, g with h (f x y) == g x (h y) at all x, y: compose
-- h (foldr f e) (C x xs) == g x (compose h (foldr f e) xs).
--
-- The statement is for all types. It is tested at types with three values:
-- there the premise can be decided, and at a type with two values some wrong
-- versions of `foldr` always pass. f is changed to satisfy the premise where
-- that is possible.
module FuseStepProps where

import FoldrUniversal
import Prelude hiding (foldr)
import Say

p_fuseStep :: (Ordering -> Ordering) -> (Ordering -> Ordering -> Ordering) -> Ordering -> (Ordering -> Ordering -> Ordering) -> Ordering -> L Ordering -> Say
p_fuseStep h f0 e g x xs =
  each three (\a -> each three (\b -> is (h (f a b) == g a (h b)))) ==>
    is (compose h (foldr f e) (C x xs) == g x (compose h (foldr f e) xs))
  where
    three = [LT, EQ, GT]
    f a b = case [c | c <- f0 a b : three, h c == g a (h b)] of { c : _ -> c; [] -> f0 a b }
