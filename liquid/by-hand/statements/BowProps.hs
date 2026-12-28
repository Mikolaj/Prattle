-- of: right liquidhaskell tests/pos/TyExpr.hs bow
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | bow :: {v:Int | 0 <= v && v < 100}
module BowProps where

import Say
import TyExpr

p_bow :: Say
p_bow = is (0 <= bow && bow < 100)
