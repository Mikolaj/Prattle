-- of: right liquidhaskell tests/pos/WhyLH.hs uappArgT
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- more than the original, p_uappArgT p_uappArgTMade: every variable is bound
-- | The types of the two parts of a well typed application fit each other. In
-- the logic of Liquid Haskell `inferType` has a value at every argument; in
-- GHC it throws at an unbound variable, so the statement gets this as an
-- additional premise. The other premise comes from the refined data type: no
-- index is negative.
module UappArgTProps where

import InferTypeProps (bound)
import Say
import WhyLH hiding (length)

p_uappArgT :: [Ty] -> UExp -> Say
p_uappArgT ctx e = is (bound (length ctx) e) ==> fits ctx e

fits :: [Ty] -> UExp -> Say
fits ctx e = is (isUApp e && isJustTy (inferType ctx e)) ==>
  is (funTyM (inferType ctx (uapp2 e)) (inferType ctx e) == inferType ctx (uapp1 e))

-- | The same at applications that are more often well typed: of a function to
-- an argument of any type, and of a variable that is built to fit; each index
-- is brought into its range.
p_uappArgTMade :: [Ty] -> Ty -> UExp -> UExp -> Say
p_uappArgTMade ctx0 t body0 e0 = case inferType ctx e of
    Nothing -> is False ==> is False
    Just s -> let body = near (1 + length ctx) body0 in fits ctx (UApp (ULam s body) e) /\ fits (TyFun s t : ctx) (UApp (UVar 0) (up e))
  where { ctx = TyFun t t : t : ctx0; e = near (length ctx) e0 }

-- | The indices of an expression, each reduced below the number of variables
-- that are bound there.
near :: Int -> UExp -> UExp
near n e = case e of { UVar i -> UVar (i `mod` n); UApp a b -> UApp (near n a) (near n b); ULam t b -> ULam t (near (n + 1) b) }

-- | Adds one more variable around an expression that has no binder; other
-- expressions stay as they are.
up :: UExp -> UExp
up e = case e of { UVar i -> UVar (i + 1); UApp a b -> UApp (up a) (up b); ULam _ _ -> e }
