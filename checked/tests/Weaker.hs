-- | Where GHC has a value and the machine has none, on purpose.
--
-- A function that builds an exception has no value here, since GHC's
-- constructor has three fields, which a pattern can extract: with a constructor
-- without fields the machine would return the first argument instead of the
-- last one.
--
-- `isUpperCase` and `isLowerCase` read the last word of their table with up to
-- 7 bytes after the end of the literal, which GHC finds in memory and does not
-- use.
module Weaker where

import Data.Char (isLowerCase, isUpperCase)
import GHC.Exception (SomeException (..), errorCallException)

t_taken, t_lastUpper, t_lastLower, t_error, t_undefined :: [Int]
t_taken = [last' 1 2 3 4]
t_lastUpper = [fromEnum (isUpperCase '\127360')]
t_lastLower = [fromEnum (isLowerCase '\125248')]
t_error = [error "it throws"]
t_undefined = [undefined]

last' :: Int -> Int -> Int -> Int -> Int
last' _ _ _ d = case errorCallException "x" of SomeException _ -> d
