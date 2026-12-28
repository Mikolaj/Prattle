-- of: wrong liquidhaskell tests/measure/neg/Bag.hs *
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- true in this module: p_zorg p_prop2
-- | prop0 :: x:_ -> TT, and prop2 in the same way; zorg :: {v:Bag Int | v =
-- B.empty}. These are all the refined signatures of the module; the first is
-- the false one.
module BagProps where

import Bag
import Language.Haskell.Liquid.Bag as B
import Say

p_zorg :: Say
p_zorg = is (zorg == B.empty)

p_prop0 :: Int -> Say
p_prop0 x = is (prop0 x)

p_prop2 :: Int -> Int -> Say
p_prop2 x y = is (prop2 x y)
