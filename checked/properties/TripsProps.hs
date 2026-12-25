-- | I have a list of trips across the river, and I want the quickest of
-- them. If several trips need the same least time, I want every one of
-- them. The time of a trip is the number at its first stage. The later
-- numbers and the states do not make a trip quicker or slower. I want
-- the trips back as I wrote them, and no trips that I did not write.
-- `minSolutions` only picks. It does not check whether a trip makes sense: a
-- trip with odd numbers, even below zero, or with odd states counts like any
-- other. From no trips at all I want no trips back, and no crash.
-- free: minSolutions: the order of the trips in the answer
-- free: minSolutions: a quickest trip that is in my list several times may come back once, or as often as it is in the list, or anything between
-- free: minSolutions: what happens if some trip in the list has no stage at all, since such a trip has no time
module TripsProps where

import Numeric.Natural (Natural)
import Puzzle hiding (main)
import Say

-- Trips with at least one stage each: the first stage and the stages after it.
tripsOf :: [((Int, StateType), [(Int, StateType)])] -> [[(Int, StateType)]]
tripsOf [] = []
tripsOf ((s, ss) : ts) = (s : ss) : tripsOf ts

-- The time that a trip needs. No trip in my lists is empty, so the 0 does not
-- matter.
minutesOf :: [(Int, StateType)] -> Int
minutesOf [] = 0
minutesOf ((m, _) : _) = m

noneQuicker :: [(Int, StateType)] -> [[(Int, StateType)]] -> Bool
noneQuicker _ [] = True
noneQuicker t (u : us) = minutesOf t <= minutesOf u && noneQuicker t us

howOften :: [(Int, StateType)] -> [[(Int, StateType)]] -> Natural
howOften _ [] = 0
howOften t (u : us) = if t == u then 1 + howOften t us else howOften t us

-- Each trip in the answer is one of mine, unchanged, and it is not there more
-- often than I wrote it down. So from no trips you give me no trips.
-- not proved: the plain function is not connected to the program yet
p_onlyMyTrips :: [((Int, StateType), [(Int, StateType)])] -> Say
p_onlyMyTrips ts = each (minSolutions (tripsOf ts)) (\t -> is (howOften t (minSolutions (tripsOf ts)) <= howOften t (tripsOf ts)))

-- No trip in my list is quicker than a trip that you give me.
-- not proved: the plain function is not connected to the program yet
p_onlyQuickest :: [((Int, StateType), [(Int, StateType)])] -> Say
p_onlyQuickest ts = each (minSolutions (tripsOf ts)) (\t -> is (noneQuicker t (tripsOf ts)))

-- If no trip in my list is quicker than this one of mine, then you give it to
-- me. One quickest trip is not enough if there are more.
-- not proved: the plain function is not connected to the program yet
p_allQuickest :: [((Int, StateType), [(Int, StateType)])] -> Say
p_allQuickest ts = each (tripsOf ts) (\t -> is (noneQuicker t (tripsOf ts)) ==> is (t `elem` minSolutions (tripsOf ts)))
