-- of: right liquidhaskell tests/ple/pos/SKILam.hs makeS
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | makeS s t u g :: Prop (Env g) -> Prop (Value ((s -> t -> u) -> (s -> t) ->
-- s -> u)), for all types s, t, u, all contexts g and all environments that
-- fit g.
--
-- The evidence `Prop (Value t)` becomes a test, `good`: the types stored in
-- a value are right, and so are those of its results at two values of its
-- argument type. The input values are generated, one for each type and number;
-- if one is a function, it stops the test when it is called with a value of
-- another type.
module SkiProps where

import SKILam
import Say

p_makeS :: Ty -> Ty -> Ty -> [Ty] -> [Int] -> Say
p_makeS s t u g ks = tested (depth s <= 2 && depth t <= 1 && depth u <= 2 && length g <= 2 && all ((<= 1) . depth) g) $
  is (good (sType s t u) (makeS s t u (foldr Cons Nil g) (env g ks)))

depth :: Ty -> Int
depth t = case t of { Iota -> 0; Arrow a b -> 1 + max (depth a) (depth b) }

-- | An environment that fits the context.
env :: [Ty] -> [Int] -> Env
env g ks = case g of { [] -> Empty; t : r -> With t (foldr Cons Nil r) (made t (case ks of { k : _ -> k; [] -> 0 })) (env r (drop 1 ks)) }

made :: Ty -> Int -> Value
made t k = case t of { Iota -> VIota k; Arrow a b -> VFun a b (\x -> if good a x then made b (k + code x) else error "called with a value of another type") }

code :: Value -> Int
code v = case v of { VIota k -> k; VFun a _ f -> 1 + code (f (made a 1)) }

good :: Ty -> Value -> Bool
good t v = case (t, v) of
  (Iota, VIota k) -> k == k
  (Arrow a b, VFun a' b' f) -> a == a' && b == b' && all (\k -> good b (f (made a k))) [0, 1]
  _ -> False
