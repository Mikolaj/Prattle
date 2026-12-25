-- | `Integer`: no function here is total because of a bound, and the numbers
-- may be negative.
module Whole (down, next, digits, mixed, toNat, toInt, fromInt) where

import Data.Word (Word8)
import Numeric.Natural (Natural)

down :: Integer -> Integer
down n
  | n <= 0 = 0
  | otherwise = down (n - 1)

next :: Integer -> Integer
next n = if n == -3 then 9223372036854775808 else n + 1

-- the conversions, and `mod`, which rounds down
digits :: Word8 -> Integer -> Word8
digits w n = fromIntegral (toInteger w + n * (-7) `mod` 10)

mixed :: Natural -> Int -> Integer
mixed n i = toInteger n - toInteger i

toNat :: Integer -> Natural
toNat z = fromInteger z + 5

toInt :: Natural -> Int
toInt n = fromIntegral n

fromInt :: Int -> Natural
fromInt i = fromIntegral i
