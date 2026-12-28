-- of: right liquidhaskell tests/ple/pos/PadLeft.hs leftPadObvious
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- more than the original, p_leftPadObvious: n - size xs is in the range of `Int`
-- | leftPad n c xs = if size xs < n then replicate (n - size xs) c ++ xs else
-- xs
module PadLeftProps where

import qualified PadLeft as P
import Say

-- as it stands: false for GHC's numbers, where minBound - 1 is the largest
-- number
p_leftPadAsItStands :: Eq a => Int -> a -> [a] -> Say
p_leftPadAsItStands n c xs = tested (n < 1000) (same n c xs)

p_leftPadObvious :: Eq a => Int -> a -> [a] -> Say
p_leftPadObvious n c xs = is (minBound + P.size xs <= n) ==> tested (n < 1000) (same n c xs)

same :: Eq a => Int -> a -> [a] -> Say
same n c xs = is (P.leftPad n c xs == if P.size xs < n then P.replicate (n - P.size xs) c P.++ xs else xs)
