-- | GHC's @Int#@, an integer from -2^63 to 2^63 - 1, like @Int64.antt@.
--
-- The three functions before 'wrap_int' are those of the same name in
-- @RattleIntegers.Integer@. At a divisor of 0, which 'Machine' excludes, they
-- are undefined here, but have a value in AnTT.
--
-- The last four are those of @Prim.Native.Nat@, where 'to_the' is @◌^◌@.
-- They work digit by digit, since the operations of @Data.Bits@ at a @Natural@
-- use arrays, which the machine does not have.
module Int64
  ( magnitude, floor_div, modulo, wrap_int, word_of, floor_quot, floor_rem
  , bit_and, bit_or, bit_xor, to_the
  ) where

import Numeric.Natural (Natural)

magnitude :: Integer -> Natural
magnitude z = fromInteger (abs z)

floor_div :: Integer -> Natural -> Integer
floor_div z n = z `div` toInteger n

modulo :: Integer -> Natural -> Natural
modulo z n = fromInteger (z `mod` toInteger n)

-- | The low 64 bits, read as two's complement.
wrap_int :: Integer -> Integer
wrap_int z =
  let bits = modulo z 18446744073709551616
  in if bits < 9223372036854775808
     then toInteger bits
     else toInteger bits - 18446744073709551616

-- | GHC's @int2Word#@.
word_of :: Integer -> Natural
word_of z = modulo z 18446744073709551616

-- | Division that rounds down, for a divisor of either sign.
floor_quot :: Integer -> Integer -> Integer
floor_quot x y =
  if 0 <= y
  then floor_div x (magnitude y)
  else floor_div (negate x) (magnitude y)

-- | The remainder of 'floor_quot', which has the sign of the divisor.
floor_rem :: Integer -> Integer -> Integer
floor_rem x y =
  if 0 <= y
  then toInteger (modulo x (magnitude y))
  else negate (toInteger (modulo (negate x) (magnitude y)))

-- | The binary digits that are set in both numbers.
bit_and :: Natural -> Natural -> Natural
bit_and m n =
  if m == 0 then 0
  else 2 * bit_and (m `quot` 2) (n `quot` 2) + (m `rem` 2) * (n `rem` 2)

-- | Those set in one or both.
bit_or :: Natural -> Natural -> Natural
bit_or m n =
  if m == 0 then n
  else 2 * bit_or (m `quot` 2) (n `quot` 2)
    + (if m `rem` 2 == 0 then n `rem` 2 else 1)

-- | Those set in exactly one.
bit_xor :: Natural -> Natural -> Natural
bit_xor m n =
  if m == 0 then n
  else 2 * bit_xor (m `quot` 2) (n `quot` 2) + (m `rem` 2 + n `rem` 2) `rem` 2

to_the :: Natural -> Natural -> Natural
to_the m n = if n == 0 then 1 else to_the m (n - 1) * m
