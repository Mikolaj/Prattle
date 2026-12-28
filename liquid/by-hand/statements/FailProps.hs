-- of: wrong liquidhaskell tests/pos/Fail.hs unsafe
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | unsafe :: () -> { 0 == 1 }. The program of a theorem is its proof: the
-- equation is claimed, and the proof is not run.
module FailProps where

import Say

p_unsafe :: Say
p_unsafe = is ((0 :: Int) == 1)
