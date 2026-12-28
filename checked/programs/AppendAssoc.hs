-- From EquationalReasoningInLiquidHaskell,
-- src/02-Reasoning-About-Programs.lhs; Copyright (c) 2018 Niki Vazou, MIT, see
-- LICENSES/EquationalReasoningInLiquidHaskell.txt and THIRD-PARTY.md
{-@ LIQUID "--reflection" @-}
{-@ LIQUID "--ple"        @-}

module AppendAssoc where

import Prelude hiding (reverse, (++), length)

{-@ infix   ++ @-}
{-@ reflect ++ @-}
{-@ (++) :: xs:[a] -> ys:[a] -> {os:[a] | length os == length xs + length ys} @-}
(++) :: [a] -> [a] -> [a]
[]     ++ ys = ys
(x:xs) ++ ys = x:(xs ++ ys)
