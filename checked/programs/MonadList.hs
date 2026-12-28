-- From liquidhaskell, tests/ple/pos/MonadList.hs; Copyright (c) 2013-2014,
-- Ranjit Jhala, BSD-3-Clause, see LICENSES/liquidhaskell.txt and THIRD-PARTY.md
{-@ LIQUID "--reflection" @-}
{-@ LIQUID "--ple"        @-}
{-@ LIQUID "--etabeta"    @-}

module MonadList where

import Prelude hiding (return, (>>=), (++))

-- We define a custom list type to prevent the SMT solver from
-- making it too easy
data List a = Nil | Cons a (List a)

{-@ infix   ++ @-}
{-@ reflect ++ @-}
(++) :: List a -> List a -> List a
Nil         ++ ys = ys
(Cons x xs) ++ ys = x `Cons` (xs ++ ys)

{-@ infix   >>= @-}
{-@ reflect >>= @-}
(>>=) :: List a -> (a -> List b) -> List b
Nil         >>= _ = Nil
(Cons x xs) >>= f = f x ++ (xs >>= f)
