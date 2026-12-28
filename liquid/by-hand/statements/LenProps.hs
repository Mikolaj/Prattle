-- of: wrong liquidhaskell tests/measure/neg/Len01.hs *
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- true in this module: p_callOfDie
-- | bloop calls `safeHd` with "", but `safeHd` requires a non-empty list: the
-- condition of that call. The other call, `die "safeHd"`, requires `false`,
-- and `safeHd` makes it only where its argument is empty.
module LenProps where

import Len01
import Say

p_callOfSafeHd :: Say
p_callOfSafeHd = is (0 < length "")

-- the call of `die`, for each argument that `safeHd` may get: this one holds
p_callOfDie :: [Int] -> Say
p_callOfDie xs = is (0 < length xs) ==> is (safeHd xs == head xs)
