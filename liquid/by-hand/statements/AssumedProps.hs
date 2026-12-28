-- of: right liquidhaskell tests/basic/pos/AssmRefl03.hs test
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | test :: { foobar 2 }; Liquid Haskell is told to assume that `foobar n` is n
-- `mod` 2 == 0, and in GHC it is n `mod` 2 <= 4
module AssumedProps where

import AssmRefl02A (foobar)
import Say

p_test :: Say
p_test = is (foobar 2)
