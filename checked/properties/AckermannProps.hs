-- | The Ackermann function increases in its second argument, as Liquid Haskell
-- proves: `lemma3_gen`, see AckermannSides.hs.
-- That is false for GHC's numbers where `ack n y` wraps around above
-- maxBound. Hence there is a premise that the value over the natural numbers is
-- below 2^63. GHC cannot compute whether it is met, so the theorem has it, and
-- the test requires small numbers.
module AckermannProps where

import AckermannSides
import Say

-- | Numbers for which `ack n y` is below 2^63 and is computed quickly.
small :: Int -> Int -> Bool
small n y = n == 0 && y <= maxBound - 2 || n == 1 && y < 1000 || n == 2 && y <= 12 || n == 3 && y <= 2

-- not proved: the theorem is lemma3_gen-both of proofs/ackermann, for all numbers at which the value stays below 2^63; only the test needs `small` and the remainder for n, since a random number is seldom below 4
p_lemma3_gen :: Int -> Int -> Int -> Say
p_lemma3_gen k x y = is (0 <= n && 0 <= x && x < y && small n y) ==> is (lemma3_gen_left n x y < lemma3_gen_right n x y)
  where n = k `mod` 4
