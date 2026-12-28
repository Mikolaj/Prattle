{-# LANGUAGE GHC2024 #-}
-- | Conditions that stop, for the converted properties. In the logic of Liquid
-- Haskell each term has a value, so if a condition in a premise stops, it is
-- unknown, and refutes nothing. Nothing is recorded here: this is the module
-- that Prattle reads. The tests on GHC use `noting/Stops.hs` instead.
module Stops (passing, tried, (==>)) where

import Say ((==>))

-- | A value that a test gets only where the first argument holds; elsewhere the
-- test is skipped.
passing :: Bool -> a -> a
passing _ x = x

-- | The second argument, which is the answer; the first one is the answer for a
-- run in which evaluating the second one stops.
tried :: a -> a -> a
tried _ x = x
