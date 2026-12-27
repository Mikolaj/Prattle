-- | Not properties of a program: for each, the harness has to report what the
-- name of the property says (`properties.sh bite`).
module BiteProps where

import Data.Word (Word8)
import Numeric.Natural (Natural)
import Say

p_FAILED_sum :: Int -> Int -> Say
p_FAILED_sum x y = "a sum is not below its part" .: is (x + y >= x)

p_FAILED_equal :: [Word8] -> Say
p_FAILED_equal xs = is (length xs < 2) \/ is (last xs /= head xs)

p_FAILED_throws :: Int -> Say
p_FAILED_throws x = is (100 `div` x <= 100)

p_idle_never :: Natural -> Say
p_idle_never x = is (x < 0) ==> is (x == 1)

p_idle_rarely :: Natural -> Natural -> Say
p_idle_rarely x y = is (x == 77 && y == 78) ==> is False

p_idle_part :: Natural -> Say
p_idle_part x = is (x == x) /\ (is (x < 0) ==> is False)

-- | Half of the tests reach its second premise, and none meets it.
p_idle_behind :: Natural -> Say
p_idle_behind x = is (x == x) /\ (is (even x) ==> (is (x < 0) ==> is False))

-- | A handful of the tests reach its premise, and none meets it.
p_idle_seldom :: Natural -> Natural -> Say
p_idle_seldom x y = is (x == x) /\ (if y == 5 then is (x < 0) ==> is False else is True)

-- | A premise that is never decided counts as not met; the claim is false from
-- 4 on.
p_idle_undecided :: Natural -> Say
p_idle_undecided x = every naturals (\y -> is (x * y == y * x)) ==> is (x <= 3)

-- | False, but no test can show it: for the odd numbers the answer is Unknown.
p_silent_even :: Natural -> Say
p_silent_even x = some naturals (\y -> is (2 * y == x))

p_silent_every :: Natural -> Say
p_silent_every x = every naturals (\y -> is (x + y >= x))

-- | False, and never evaluated where it is false.
p_idle_untested :: Natural -> Say
p_idle_untested x = tested (x < 0) (is False)

-- | False from 6 on, where its premise holds but the test must not be run: so
-- the premise is met in no test.
p_idle_skipped :: Natural -> Say
p_idle_skipped x = is (x == x) /\ (is (x > 5) ==> tested (x < 5) (is False))

-- | The part under `tested` is reached only where it must not be tested:
-- elsewhere the first part has decided.
p_idle_aside :: Natural -> Say
p_idle_aside x = is (x > 5) \/ tested (x > 5) (is False)

-- | What is beside a part that is not evaluated is still tested there.
p_FAILED_beside :: Natural -> Say
p_FAILED_beside x = tested (x < 1000) (is (x == x)) /\ is (x < 1000)

p_passed_tested :: Natural -> Say
p_passed_tested x = tested (x < 5) (is (x < 5))

p_passed_some :: Natural -> Say
p_passed_some x = some (among [x ..]) (\y -> is (y > x))

-- | Its smallest constructor has a field, so a value has to be made even at
-- size 0.
data UVar = UVar Int | UApp UVar UVar

p_passed_deep :: UVar -> Say
p_passed_deep t = is (depth t >= 1)

depth :: UVar -> Int
depth (UVar _) = 1
depth (UApp a b) = 1 + max (depth a) (depth b)

-- | True, and slow on any machine from 1000 on: a run that exceeds its time
-- neither passes nor fails.
p_no_slow :: Natural -> Say
p_no_slow x = is (x < 1000 || busy 4000000000 >= 0)

-- | True, and runs out of memory from 1000 on.
p_no_room :: Natural -> Say
p_no_room x = is (x < 1000 || kept [x .. x + 400000000])

kept :: [Natural] -> Bool
kept xs = length xs > 0 && not (null xs)

-- | False above 1000, and from 500 up to there slow on any machine: a smaller
-- case must not be printed if it ran out of time instead of answering No.
p_FAILED_slow1000 :: Natural -> Say
p_FAILED_slow1000 x = is (x <= 1000 && (x <= 500 || busy 4000000000 >= 0))

busy :: Natural -> Natural
busy n = if n == 0 then 0 else busy (n - 1)

-- | False only where the difference wraps around, near the least `Int`.
p_FAILED_wraps :: Int -> [Word8] -> Say
p_FAILED_wraps n xs = is (length xs < n) \/ is (n - length xs <= 0)

-- | It fails only if both keys are in the list too, so a test has to draw them
-- there.
p_FAILED_pool :: Natural -> Natural -> [Natural] -> Say
p_FAILED_pool x y xs = is (length xs < 3 || x <= 100 || y <= 100 || x == y || not (elem x xs) || not (elem y (drop 2 xs)))
