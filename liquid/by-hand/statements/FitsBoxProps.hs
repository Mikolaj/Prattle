-- of: wrong liquidhaskell tests/typeclasses/neg/UninterpretedMeasurePoly.hs *
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | `fitsBoxShort x b` calls `fitsBox x b`, which requires size x <= bcap
-- b, but only size x <= bcap b + 1 is given. The measure `bcap` has no
-- definition: the statement is for every function in its place. No value of
-- the program occurs in it, since both functions return ().
module FitsBoxProps where

import Say
import UninterpretedMeasurePoly

newtype Thing = Thing Int
instance Sized Thing where size (Thing n) = n

p_callOfFitsBox :: (Int -> Int) -> Int -> Int -> Say
p_callOfFitsBox bcap x b = is (0 <= size (Thing x)) ==> is (size (Thing x) <= bcap b + 1) ==> is (size (Thing x) <= bcap b)
