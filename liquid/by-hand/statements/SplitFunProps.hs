-- of: right liquidhaskell tests/benchmarks/popl18/ple/pos/Unification.hs split_fun
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | apply s (TFun t1 t2) == TFun (apply s t1) (apply s t2)
module SplitFunProps where

import Say
import Unification

p_splitFun :: Term -> Term -> Substitution -> Say
p_splitFun t1 t2 s = is (apply s (TFun t1 t2) == TFun (apply s t1) (apply s t2))
