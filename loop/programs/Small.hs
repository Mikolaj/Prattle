{-# LANGUAGE GHC2024 #-}
-- | Test programs for the loop: each uses only one or two features, so that a
-- fault in how they are read shows in the result.
module Small where

import Data.Word (Word8)
import Numeric.Natural (Natural)

less, atMost, equal, minus, order, quotient, remainder, literal :: Natural -> Natural -> Natural
less a b = if a < b then 10 else 20
atMost a b = if a <= b then 10 else 20
equal a b = if a == b then 10 else 20
minus a b = if b <= a then a - b else 7
order a b = case compare a b of LT -> 10; EQ -> 20; GT -> 30
quotient a b = if b == 0 then 7 else a `quot` b
remainder a b = if b == 0 then 7 else a `rem` b
literal a b = if a == 0 then 1 else if a == 1 then 2 else b

-- | Throws where a is less than b.
bare :: Natural -> Natural -> Natural
bare a b = a - b

choose :: Bool -> Natural -> Natural -> Natural
choose c a b = if c then a else b

no :: Bool -> Bool
no c = not c

two, one :: Bool -> Bool -> Bool
two a b = a && b
one a b = a || b

orZero :: Maybe Natural -> Natural
orZero Nothing = 0
orZero (Just n) = n + 1

swapped :: (Natural, Natural) -> (Natural, Natural)
swapped (a, b) = (b, a)

largest :: Natural -> [Natural] -> Natural
largest m [] = m
largest m (n : ns) = if m < n then largest n ns else largest m ns

distance, divided, modulo, rest, below :: Integer -> Integer -> Integer
distance a b = if a < b then b - a else a - b
divided a b = if b == 0 then -7 else a `div` b
modulo a b = if b == 0 then -7 else a `mod` b
rest a b = if b == 0 then -7 else a `rem` b
below a b = if a <= b then a * b else negate a

-- | Wraps around at the largest `Int`.
next, times :: Int -> Int -> Int
next a b = if a == b then a + 1 else b - 1
times a b = if a < b then a * b else negate b

byte :: Word8 -> Word8 -> Word8
byte a b = if a < b then a + b else a - b

-- | The conversion is evaluated and its result is not used: throws where a is
-- less than b.
forced :: Natural -> Natural -> Natural
forced a b = let !_n = fromIntegral (a - b) :: Int in 1

-- | The difference is not evaluated where it is not used.
unused :: Natural -> Natural -> Natural
unused a b = let n = a - b in if a < b then 0 else n
