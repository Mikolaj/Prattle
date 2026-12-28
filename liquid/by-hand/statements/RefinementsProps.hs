-- of: wrong liquidhaskell tests/neg/CheckRefinements.hs *
-- The signature, and those definitions in this file that come from its
-- measures, are from there: BSD-3-Clause, Copyright (c) 2013-2014, Ranjit
-- Jhala, see originals/liquidhaskell/LICENSE.
-- | bad :: x:Int -> {v:Bool | positive x}, where `positive` requires a number
-- above 0, and test :: () -> {v:() | get 0 Nil == 0}, where `get` requires a
-- list longer than its number. What is refused is a call inside a refinement,
-- so the statement is the condition of that call; that `bad` is `undefined`
-- is accepted.
module RefinementsProps where

import CheckRefinements
import Say

p_callOfPositive :: Int -> Say
p_callOfPositive x = is (0 < x)

p_callOfGet :: Say
p_callOfGet = is (0 <= (0 :: Int) && 0 < mylen Nil)
