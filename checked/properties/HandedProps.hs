-- | What 'Handed' should do, stated as equations that a wrong version does not
-- satisfy.
-- no answer: times: no small input gives a short value within the time limit, since one of its arguments is a function
-- no answer: climb: no small input gives a short value within the time limit, since one of its arguments is a function
module HandedProps where

import Handed
import Numeric.Natural (Natural)
import Say

-- not proved: no draft has been finished
p_timesNone :: Natural -> Say
p_timesNone x = is (times 0 (const Nothing) x == Just x)

-- not proved: no draft has been finished
p_timesAdds :: Natural -> Natural -> Say
p_timesAdds n x = tested (n < 1000) $ is (times n (Just . (+ 2)) x == Just (x + 2 * n))

-- not proved: no draft has been finished
p_timesStops :: Natural -> Natural -> Say
p_timesStops n x = is (times (n + 1) (const Nothing) x == Nothing)

-- | For a number that 3 divides, the result is half of it.
-- not proved: no draft has been finished
p_thinnedOfThird :: Natural -> Say
p_thinnedOfThird n = is (thinned (3 * n + 3) == Just ((3 * n + 3) `div` 2))

-- not proved: no draft has been finished
p_thinnedOfNext :: Natural -> Say
p_thinnedOfNext n = is (thinned (3 * n + 4) == thinned ((3 * n + 4) `div` 2))

-- not proved: not attempted yet
p_thinnedLeast :: Say
p_thinnedLeast = is (thinned 0 == Just 0) /\ is (thinned 1 == Just 1)

-- | For a number that leaves 2 when divided by 3, the half is thinned twice.
-- not proved: not attempted yet
p_thinnedTwice :: Natural -> Say
p_thinnedTwice n = is (thinned (3 * n + 2) == (case thinned ((3 * n + 2) `div` 2) of { Just y -> thinned y; Nothing -> Nothing }))

-- | Subtracts one each time, and has no result below 0: the function fails
-- after some steps, and not at the first.
-- not proved: not attempted yet
p_timesDown :: Natural -> Natural -> Say
p_timesDown n x = tested (n < 1000) $ is (times n (\y -> if y == 0 then Nothing else Just (y - 1)) x == (if n <= x then Just (x - n) else Nothing))

-- | Written with the program in view.
-- not proved: not attempted yet
p_climb :: (Natural -> Natural) -> Natural -> Natural -> [Natural] -> Say
p_climb next n x ns = tested (n < 1000) $ is (climb next n x ns == [y | (y, _) <- zip (iterate next x) [1 .. n]] ++ ns)

-- | Written with the program in view.
-- not proved: not attempted yet
p_stairs :: Natural -> Natural -> [Natural] -> Say
p_stairs high n ns = tested (n < 1000) $ is (stairs high n ns == [high * k | k <- [1 .. n]] ++ ns)
