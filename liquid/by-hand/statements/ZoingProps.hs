-- of: right liquidhaskell tests/reflect/pos/DoubleLit.hs zoing
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | zoing :: {v:Double | v = 3.14}, which Liquid Haskell proves with real
-- numbers
module ZoingProps where

import DoubleLit
import Say

p_zoing :: Say
p_zoing = ("zoing is " ++ show zoing) .: is (zoing == 3.14)
