-- From liquidhaskell, tests/benchmarks/popl18/ple/pos/FoldrUniversal.hs;
-- Copyright (c) 2013-2014, Ranjit Jhala, BSD-3-Clause, see
-- LICENSES/liquidhaskell.txt and THIRD-PARTY.md
-- | Universal property of foldr a la Zombie
-- | cite : http://www.seas.upenn.edu/~sweirich/papers/congruence-extended.pdf

{-@ LIQUID "--reflection"     @-}
{-@ LIQUID "--ple"     @-}

module FoldrUniversal where

import Prelude hiding (foldr)

-- | foldrUniversal
{-@ axiomatize foldr @-}
foldr :: (a -> b -> b) -> b -> L a -> b
foldr f b (C x xs) = f x (foldr f b xs)
foldr f b Emp      = b


{-@ axiomatize compose @-}
compose :: (b -> c) -> (a -> b) ->  a -> c
compose f g x = f (g x)

data L a = Emp | C a (L a)
{-@ data L [llen] a = Emp | C {hs :: a, tl :: L a} @-}
