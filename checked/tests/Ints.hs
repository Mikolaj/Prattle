-- | A value as a list of `Int`, which is what `test.py` compares: different
-- values give different lists.
module Ints (Ints (..)) where

import Data.Word (Word8)
import Numeric.Natural (Natural)

class Ints a where ints :: a -> [Int]

instance Ints Int where ints n = [n]
instance Ints Word8 where ints n = [fromIntegral n]
instance Ints Bool where ints b = [if b then 1 else 0]
instance Ints () where ints () = [0]
instance Ints Ordering where ints o = [case o of { LT -> 0; EQ -> 1; GT -> 2 }]
-- | The sign, the number of digits and the digits in base 2 ^ 62, the lowest
-- first.
instance Ints Integer where
  ints z = sign : length ds : ds
   where
    sign = if z < 0 then -1 else if z == 0 then 0 else 1
    ds = go (abs z)
    go n = if n == 0 then [] else fromInteger (n `rem` 4611686018427387904) : go (n `quot` 4611686018427387904)
instance Ints Natural where ints n = ints (toInteger n)
instance Ints a => Ints [a] where ints xs = length xs : concatMap ints xs
instance Ints a => Ints (Maybe a) where ints m = case m of { Nothing -> [0]; Just x -> 1 : ints x }
instance (Ints a, Ints b) => Ints (Either a b) where ints e = case e of { Left x -> 0 : ints x; Right y -> 1 : ints y }
instance (Ints a, Ints b) => Ints (a, b) where ints (a, b) = ints a ++ ints b
instance (Ints a, Ints b, Ints c) => Ints (a, b, c) where ints (a, b, c) = ints a ++ ints b ++ ints c
instance (Ints a, Ints b, Ints c, Ints d) => Ints (a, b, c, d) where ints (a, b, c, d) = ints a ++ ints b ++ ints c ++ ints d
