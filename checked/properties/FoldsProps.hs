-- | What the functions of `Folds` are for: `allTrue` finds no False, `joined`
-- puts lists one after another, `thereAll` returns all values in their order
-- or, if one is missing, `Nothing`, and `lengths` counts the elements of two
-- lists together.
module FoldsProps where

import Folds
import Numeric.Natural (Natural)
import Say

-- | The length, as a number without an upper limit.
size :: [a] -> Natural
size [] = 0
size (_ : xs) = 1 + size xs

noFalse :: [Bool] -> Bool
noFalse [] = True
noFalse (x : xs) = if x then noFalse xs else False

justs :: [Natural] -> [Maybe Natural]
justs [] = []
justs (x : xs) = Just x : justs xs

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_allTrueNoFalse :: [Bool] -> [Bool] -> Say
p_allTrueNoFalse xs ys = is (allTrue xs == noFalse xs) /\ is (not (allTrue (xs ++ False : ys)))

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_joinedParts :: [Natural] -> [[Natural]] -> [[Natural]] -> Say
p_joinedParts x xs ys = is (joined [x] == x) /\ is (joined (xs ++ ys) == joined xs ++ joined ys)

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_thereAllThere :: [Natural] -> Say
p_thereAllThere xs = is (thereAll (justs xs) == Just xs)

-- not proved: AnTT rejected the first draft, and the next one has not been run
p_thereAllMissing :: [Maybe Natural] -> [Maybe Natural] -> Say
p_thereAllMissing xs ys = is (thereAll (xs ++ Nothing : ys) == Nothing)

-- refuted, which no test shows: it does not hold for a list of 2^63 elements or more, where the `Int` that `length` returns is negative and `fromIntegral` of it throws; no test can have that many
p_lengthsBoth :: [Bool] -> [Natural] -> Say
p_lengthsBoth xs ys = is (lengths xs ys == size xs + size ys)

-- | `p_lengthsBoth` for lists whose length fits in an `Int`.
-- not proved: not attempted yet
p_lengthsShort :: [Bool] -> [Natural] -> Say
p_lengthsShort xs ys = is (size xs < 9223372036854775808 && size ys < 9223372036854775808) ==> is (lengths xs ys == size xs + size ys)
