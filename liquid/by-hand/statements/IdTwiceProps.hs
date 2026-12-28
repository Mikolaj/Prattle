-- of: right liquidhaskell tests/benchmarks/sf/Basics.hs thmIdTwice
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | thmIdTwice :: f:(x:Bool -> {v:Bool | v = x}) -> b:Bool -> { f (f b) = b };
-- no program of the module occurs in it
module IdTwiceProps where

import Say

p_idTwice :: (Bool -> Bool) -> Bool -> Say
p_idTwice f b = each [False, True] (\x -> is (f x == x)) ==> is (f (f b) == b)
