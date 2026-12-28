-- of: right liquidhaskell tests/ple/pos/PadLeft.hs replicate
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | replicate :: n:Nat -> a -> {v:[a] | size v = n}
module ReplicateProps where

import qualified PadLeft as P
import Say

p_replicate :: Int -> a -> Say
p_replicate n c = is (0 <= n) ==> tested (n <= 1000) (is (P.size (P.replicate n c) == n))
