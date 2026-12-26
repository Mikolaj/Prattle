-- | What insertion is for: a sorted list stays sorted, and has each element
-- as often as before, except for the new one. What `largest` is for: it is
-- one of the elements, and none is above it. Both hold for any instance that
-- obeys the laws of `Ord`. For `compare` on lists: the first difference
-- decides, and with the arguments exchanged the result is the opposite. The
-- other properties say what decides in the instances of `Card` and of `Pair`,
-- in `before` and in `both'`.
-- free up to 38: insertBy': any value may be replaced by another one that the instance does not distinguish from it, and such values may come in any order
-- free up to 40: largest: any value may be replaced by another one that the instance does not distinguish from it
module OrderProps where

import Numeric.Natural (Natural)
import Order
import Say

inOrder :: Ord a => [a] -> Bool
inOrder [] = True
inOrder (x : xs) = below x xs && inOrder xs

-- | Whether this is not above the first element.
below :: Ord a => a -> [a] -> Bool
below _ [] = True
below x (y : _) = x <= y

times :: Eq a => a -> [a] -> Natural
times _ [] = 0
times y (x : xs) = if y == x then 1 + times y xs else times y xs

above :: Ord a => a -> [a] -> Bool
above _ [] = True
above m (x : xs) = x <= m && above m xs

p_insertInOrder :: Ord a => a -> [a] -> Say
p_insertInOrder x ys = is (inOrder ys) ==> is (inOrder (insertBy' x ys))

p_insertKeeps :: Ord a => a -> a -> [a] -> Say
p_insertKeeps y x ys = is (times y (insertBy' x ys) == times y (x : ys))

p_largestAbove :: Ord a => a -> [a] -> Say
p_largestAbove x ys = is (above (largest x ys) (x : ys))

p_largestThere :: Ord a => a -> [a] -> Say
p_largestThere x ys = is (times (largest x ys) (x : ys) /= 0)

-- not proved: not attempted yet
p_orderFirst :: Int -> Int -> [Int] -> [Int] -> Say
p_orderFirst x y xs ys = is (order (x : xs) (y : ys) == if x < y then LT else if y < x then GT else order xs ys) /\ is (order [] (x : xs) == LT)

opposite :: Ordering -> Ordering
opposite o = case o of LT -> GT; EQ -> EQ; GT -> LT

-- not proved: `Says.hs` cannot print a proposition without a type variable together with those that have one, since the two import the same names at different types
p_orderTurned :: [Int] -> [Int] -> Say
p_orderTurned xs ys = is (order ys xs == opposite (order xs ys)) /\ is ((order xs ys == EQ) == (xs == ys))

-- | Compares the numbers, and the suits if the numbers are the same, whatever
-- the order of the fields.
-- not proved: not attempted yet
p_cardOrder :: Suit -> Natural -> Suit -> Natural -> Say
p_cardOrder s m t n = is ((Card s m < Card t n) == (m < n || m == n && s < t)) /\ is (Clubs < Hearts && Hearts < Spades)

-- not proved: not attempted yet
p_beforeFirst :: Char -> Char -> String -> String -> Say
p_beforeFirst c d s t = is (before (c : s) (d : t) == (c < d || c == d && before s t)) /\ is (before "" (c : s)) /\ is (not (before s ""))

-- not proved: not attempted yet
p_bothFirst :: Int -> Char -> Int -> Char -> Say
p_bothFirst a c b d = is (both' (a, c) (b, d) == (if a < b then LT else if b < a then GT else if c < d then LT else if d < c then GT else EQ))

-- not proved: not attempted yet
p_closedBest :: Say
p_closedBest = is (closedBest == Card Hearts 3)

-- | `largest` at three instances: one of the library, one derived, and one
-- written by hand.
-- not proved: not attempted yet
p_bestInt :: Int -> [Int] -> Say
p_bestInt x ys = is (above (bestInt x ys) (x : ys)) /\ is (times (bestInt x ys) (x : ys) /= 0)

-- not proved: not attempted yet
p_bestPair :: Pair -> [Pair] -> Say
p_bestPair x ys = is (above (bestPair x ys) (x : ys)) /\ is (times (bestPair x ys) (x : ys) /= 0)

-- not proved: not attempted yet
p_best :: Card -> [Card] -> Say
p_best x ys = is (above (best x ys) (x : ys)) /\ is (times (best x ys) (x : ys) /= 0)

-- | `insertBy'` at two instances.
-- not proved: not attempted yet
p_dealInOrder :: Card -> [Card] -> Say
p_dealInOrder x ys = is (inOrder ys) ==> is (inOrder (deal x ys))

-- | The second part, here and in `p_wordsKeep`, follows from the first. It is
-- there for the tests, which seldom draw a `y` that is among the others.
-- not proved: not attempted yet
p_dealKeeps :: Card -> Card -> [Card] -> Say
p_dealKeeps y x ys = is (times y r == times y given) /\ is (all (\z -> times z r == times z given) given)
  where { r = deal x ys; given = x : ys }

-- not proved: not attempted yet
p_wordsInOrder :: String -> [String] -> Say
p_wordsInOrder x ys = is (inOrder ys) ==> is (inOrder (words' x ys))

-- not proved: not attempted yet
p_wordsKeep :: String -> String -> [String] -> Say
p_wordsKeep y x ys = is (times y r == times y given) /\ is (all (\z -> times z r == times z given) given)
  where { r = words' x ys; given = x : ys }

-- | The derived order compares the first field and then the second.
-- not proved: not attempted yet
p_pairOrder :: Natural -> Suit -> Natural -> Suit -> Say
p_pairOrder m s n t = is (compare (Pair m s) (Pair n t) == (if m < n then LT else if n < m then GT else if s < t then LT else if t < s then GT else EQ))

-- | The derived `==` compares both fields; the order of the same type is
-- written by hand.
-- not proved: not attempted yet
p_cardSame :: Suit -> Natural -> Suit -> Natural -> Say
p_cardSame s m t n = is ((Card s m == Card t n) == (s == t && m == n))

-- | This includes the case that the two are the same, which `p_cardOrder` does
-- not cover.
-- not proved: not attempted yet
p_cardCompare :: Suit -> Natural -> Suit -> Natural -> Say
p_cardCompare s m t n = is (compare (Card s m) (Card t n) == (if m < n then LT else if n < m then GT else if s < t then LT else if t < s then GT else EQ))
