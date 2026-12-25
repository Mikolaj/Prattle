-- | What the steps are for: `sevenFirst` takes one 7 from the front, and fails
-- if there is none; `all_` repeats a step as long as it succeeds, and returns
-- the results in their order. `everything` and `sevens` are `all_` of two
-- steps.
-- no answer: all_: no small input gives a short value within the time limit, since a step is a function
-- no answer: sevenFirst: no small input gives a short value within the time limit, since a step is a function
-- no answer: everything: no small input gives a short value within the time limit, since a step is a function
-- no answer: sevens: no small input gives a short value within the time limit, since a step is a function
module StepsProps where

import Numeric.Natural (Natural)
import Say
import Steps

startsWithSeven :: [Natural] -> Bool
startsWithSeven [] = False
startsWithSeven (x : _) = x == 7

-- | So many 7s in front of a list.
afterSevens :: [()] -> [Natural] -> [Natural]
afterSevens [] xs = xs
afterSevens (_ : us) xs = 7 : afterSevens us xs

-- not proved: there is a draft, but AnTT has not checked it
p_takesSeven :: [Natural] -> Say
p_takesSeven xs = case run sevenFirst (7 : xs) of { Just (_, r) -> is (r == xs); Nothing -> is False }

-- not proved: there is a draft, but AnTT has not checked it
p_onlySeven :: [Natural] -> Say
p_onlySeven xs = is (not (startsWithSeven xs)) ==> case run sevenFirst xs of { Just _ -> is False; Nothing -> is True }

-- not proved: not attempted yet
p_allSevens :: [()] -> [Natural] -> Say
p_allSevens us xs = is (not (startsWithSeven xs)) ==> case run (all_ sevenFirst) (afterSevens us xs) of { Just (vs, r) -> is (vs == us) /\ is (r == xs); Nothing -> is False }

-- | For a step that takes any number, `all_` returns all of them, in their
-- order.
-- not proved: not attempted yet
p_allInOrder :: [Natural] -> Say
p_allInOrder xs = case run (all_ (Step one)) xs of { Just (ys, r) -> is (ys == xs) /\ is (r == []); Nothing -> is False }
  where { one [] = Nothing; one (x : r) = Just (x, r) }

-- not proved: not attempted yet
p_everythingTakesAll :: [Natural] -> Say
p_everythingTakesAll xs = is (run everything xs == Just (xs, []))

-- | As many results as there are sevens, and the rest from the first other
-- number on.
-- not proved: not attempted yet
p_sevensStopsAtAnother :: [()] -> [Natural] -> Say
p_sevensStopsAtAnother us xs = is (run sevens (map (const 7) us ++ 8 : xs) == Just (us, 8 : xs))

-- | If a step never succeeds, `all_` still succeeds, and nothing is taken.
-- not proved: not attempted yet
p_allOfNoneTakesNothing :: [Natural] -> Say
p_allOfNoneTakesNothing xs = is (run (all_ never) xs == Just ([], xs))
  where never = Step (const Nothing) :: Step Natural
