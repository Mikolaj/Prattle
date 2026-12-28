-- of: right EquationalReasoningInLiquidHaskell src/02-Reasoning-About-Programs.lhs assocP
-- The signature, and those definitions in this file that come from its
-- measures, are from there: MIT, Copyright (c) 2018 Niki Vazou, see
-- originals/EquationalReasoningInLiquidHaskell/LICENSE.
-- | xs ++ (ys ++ zs) == (xs ++ ys) ++ zs
module AssocPProps where

import qualified Lists as L
import Say

p_assocP :: Eq a => [a] -> [a] -> [a] -> Say
p_assocP xs ys zs = is (xs L.++ (ys L.++ zs) == (xs L.++ ys) L.++ zs)
