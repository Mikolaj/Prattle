-- | What holds for the functions of `Endless`, for all arguments except where a
-- guard excludes long lists.
-- free up to 25: copies: any value may be replaced by another one that the instance does not distinguish from it
-- free up to 15: numbered: any value may be replaced by another one that the instance does not distinguish from it
-- free up to 32: circled: any value may be replaced by another one that the instance does not distinguish from it
-- no answer: iterates: no small input gives a short value within the time limit, since one of its arguments is a function
-- no answer: countFrom: no small input gives a short value within the time limit, since its value is an infinite list
-- fixed: padded: the length, and the element at each place
-- fixed: from: the numbers are a range, which has one list
-- fixed: naturals: the numbers are a range, which has one list
-- fixed: stepping: the numbers are a range, which has one list
-- fixed: powers: each is twice the one before, the first is 1, the end is given
-- fixed: powersBelow: twice the one before, from 1 on, and the end is given
-- fixed: threeX: it is a constant
-- fixed: firstAbove: the first number above, and there is one
-- fixed: above: the first number above, and there is one
module EndlessProps where

import Endless
import Numeric.Natural (Natural)
import Say hiding (naturals)

-- not proved: not attempted yet
p_copies :: Eq a => Int -> a -> Say
p_copies n x = is (n < 1000) ==> is (length (copies n x) == max 0 n) /\ is (all (== x) (copies n x))

-- not proved: not attempted yet
p_iterates_step :: Eq a => Int -> (a -> a) -> a -> Say
p_iterates_step n f x = is (0 <= n && n < 100) ==> is (iterates (n + 1) f x == x : iterates n f (f x))

-- not proved: not attempted yet
p_iterates_none :: Eq a => Int -> (a -> a) -> a -> Say
p_iterates_none n f x = is (n <= 0) ==> is (null (iterates n f x))

-- not proved: not attempted yet
p_numbered :: Eq a => [a] -> Say
p_numbered xs = is (map fst (numbered xs) == xs) /\ is (map snd (numbered xs) == map toInteger [0 .. length xs - 1])

-- | Each is twice the one before, all are below the bound, and the next one
-- would not be.
-- not proved: not attempted yet
p_powersBelow :: Integer -> Say
p_powersBelow n = case powersBelow n of
  [] -> is (n <= 1)
  xs -> is (take 1 xs == [1]) /\ is (all (< n) xs) /\ is (2 * last xs >= n) /\ is (and (zipWith (\a b -> b == 2 * a) xs (drop 1 xs)))

-- not proved: not attempted yet
p_padded :: Int -> String -> Say
p_padded n s = is (n < 1000) ==> is (length (padded n s) == max 0 n) /\ is (and (zipWith (==) s (padded n s))) /\ is (all (== ' ') (drop (length s) (padded n s)))

-- not proved: not attempted yet
p_powers :: Int -> Say
p_powers n = is (n < 100) ==> is (powers n == [2 ^ i | i <- [0 .. max 0 n - 1]])

-- not proved: not attempted yet
p_circled :: Eq a => Int -> [a] -> Say
p_circled n xs = is ((n <= 0 || not (null xs)) && n < 1000) ==> is (circled n xs == [xs !! mod i (length xs) | i <- [0 .. max 0 n - 1]])

-- not proved: not attempted yet
p_from :: Int -> Integer -> Say
p_from n m = is (n < 1000) ==> is (from n m == [m .. m + toInteger n - 1])

-- not proved: not attempted yet
p_naturals :: Int -> Natural -> Say
p_naturals n m = is (n < 1000) ==> is (map toInteger (naturals n m) == from n (toInteger m))

-- not proved: not attempted yet
p_stepping :: Int -> Integer -> Integer -> Say
p_stepping n a b = is (n < 1000) ==> is (stepping n a b == [a + toInteger i * (b - a) | i <- [0 .. max 0 n - 1]])

-- not proved: not attempted yet
p_above :: Integer -> Say
p_above n = is (n < 1000) ==> is (above n == max 0 (n + 1))

-- not proved: not attempted yet
p_threeX :: Int -> Say
p_threeX n = is (take n threeX == take n "xxx")

-- not proved: not attempted yet
p_countFrom :: Int -> Integer -> Say
p_countFrom n m = is (n < 1000) ==> is (take n (countFrom m) == [m .. m + toInteger n - 1])

-- | The result is in the list and above the number, and no element before it is
-- above the number; or no element is.
-- not proved: not attempted yet
p_firstAbove :: Integer -> [Integer] -> Say
p_firstAbove n xs = case break (> n) xs of
  (_, []) -> is (firstAbove n xs == n)
  (_, x : _) -> is (firstAbove n xs == x)
