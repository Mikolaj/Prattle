-- | Small functions on which rules for Core were first tried, and functions
-- with a series of tests, each of which leaves the function.
module Rules where

import Numeric.Natural (Natural)

signum' :: Natural -> Natural
signum' n = if n == 0 then 0 else 1

-- | A loop whose `case` returns functions.
pick :: [Natural] -> Natural -> Natural
pick = \xs -> case xs of { [] -> \n -> n; y : ys -> \_ -> pick ys y }

lastOr :: Natural -> [Natural] -> Natural
lastOr v [] = v
lastOr _ (x : xs) = lastOr x xs

-- | A `let` that is used twice.
shared :: Natural -> Natural -> (Natural, Natural)
shared j k = let n = j * k + 1 in (n + n, n)

four, eight, twelve :: Natural -> Natural
four n
  | n == 3 || n == 5 = 1
  | n == 7 || n > 900 = 2
  | n == 11 || n > 800 = 3
  | n == 15 || n > 700 = 4
  | otherwise = 0
eight n
  | n == 3 || n == 5 = 1
  | n == 7 || n > 900 = 2
  | n == 11 || n > 800 = 3
  | n == 15 || n > 700 = 4
  | n == 19 || n > 600 = 5
  | n == 23 || n > 500 = 6
  | n == 27 || n > 400 = 7
  | n == 31 || n > 300 = 8
  | otherwise = 0
twelve n
  | n == 3 || n == 5 = 1
  | n == 7 || n > 900 = 2
  | n == 11 || n > 800 = 3
  | n == 15 || n > 700 = 4
  | n == 19 || n > 600 = 5
  | n == 23 || n > 500 = 6
  | n == 27 || n > 400 = 7
  | n == 31 || n > 300 = 8
  | n == 35 || n > 200 = 9
  | n == 39 || n > 100 = 10
  | n == 43 || n > 80 = 11
  | n == 47 || n > 60 = 12
  | otherwise = 0
