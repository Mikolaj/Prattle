-- | Greatest common divisors and powers, by GHC's loops.
module Powers where

import Numeric.Natural (Natural)

shared :: Integer -> Integer -> Integer
shared a b = gcd a b

power :: Integer -> Natural -> Integer
power b e = b ^ e

sharedWith6 :: [Integer] -> [Integer]
sharedWith6 ns = map (gcd 6) ns
