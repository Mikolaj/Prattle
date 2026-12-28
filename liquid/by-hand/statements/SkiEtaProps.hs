-- of: right liquidhaskell tests/ple/pos/SKIEta.hs makeS1
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | makeS1 s t u :: Prop (Value (s -> t -> u)) -> Prop (Value ((s -> t) -> s ->
-- u)): for all types s, t, u and all x, good (s -> t -> u) x ==> good (..)
-- (makeS1 s t u x). In a test x comes from `made`, which returns one value
-- for each type and number; everything else is as in SkiProps.
module SkiEtaProps where

import SKIEta
import Say

p_makeS1 :: Ty -> Ty -> Ty -> Int -> Say
p_makeS1 s t u k = tested (depth s <= 2 && depth t <= 1 && depth u <= 2) $
  is (good (Arrow s (Arrow t u)) x) ==> is (good (Arrow (Arrow s t) (Arrow s u)) (makeS1 s t u x))
  where x = made (Arrow s (Arrow t u)) k

depth :: Ty -> Int
depth t = case t of { Iota -> 0; Arrow a b -> 1 + max (depth a) (depth b) }

made :: Ty -> Int -> Value
made t k = case t of { Iota -> VIota k; Arrow a b -> VFun a b (\x -> if good a x then made b (k + code x) else error "called with a value of another type") }

code :: Value -> Int
code v = case v of { VIota k -> k; VFun a _ f -> 1 + code (f (made a 1)) }

good :: Ty -> Value -> Bool
good t v = case (t, v) of
  (Iota, VIota k) -> k == k
  (Arrow a b, VFun a' b' f) -> a == a' && b == b' && all (\k -> good b (f (made a k))) [0, 1]
  _ -> False
