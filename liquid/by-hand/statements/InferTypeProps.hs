-- of: right liquidhaskell tests/pos/WhyLH.hs inferType
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | inferType :: ctx:[Ty] -> {e:UExp | freeVarBound e <= length ctx} -> Maybe
-- Ty, which says that the result has a value.
module InferTypeProps where

import Say
import WhyLH hiding (length)

-- | data UExp = UVar Nat | ..
indices :: UExp -> Bool
indices e = case e of { UVar i -> i >= 0; ULam _ b -> indices b; UApp a b -> indices a && indices b }

-- as it stands: false for GHC's numbers, since `UVar 9223372036854775807` has
-- the bound -9223372036854775808
p_inferTypeAsItStands :: [Ty] -> UExp -> Say
p_inferTypeAsItStands ctx e = is (indices e && freeVarBound e <= length ctx) ==> value (inferType ctx e)

value :: Eq a => a -> Say
value x = is (x == x)

-- | Every variable is bound by a binder or by the context, expressed without a
-- sum that can overflow.
bound :: Int -> UExp -> Bool
bound n e = case e of { UVar i -> 0 <= i && i < n; ULam _ b -> bound (n + 1) b; UApp a b -> bound n a && bound n b }

p_inferType :: [Ty] -> UExp -> Say
p_inferType ctx e = is (bound (length ctx) e) ==> value (inferType ctx e)
