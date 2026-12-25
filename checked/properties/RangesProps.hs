-- | What holds for the functions of `Ranges`, for all arguments.
-- free: stepped: no property covers a range whose first two numbers are the same
-- free: joinedBy: no property covers the empty list
-- free: text: the property is about the lines that `rows` returns, and small texts with an empty line are seldom drawn
-- free: columns: no property says that there is no empty column at the end; the tests seldom draw a small list for which another one tells
module RangesProps where

import Ranges
import Say

-- | Each two neighbours in a range are as far apart as the first two, none is
-- beyond the end, and one more step would be. This is stated in `Integer`,
-- where nothing overflows. The guard excludes ranges that have no end, and
-- long ranges.
-- not proved: not attempted yet
p_stepped :: Int -> Int -> Int -> Say
p_stepped a b c = is (a /= b && size < 1000) ==> is (map toInteger (stepped a b c) == from (toInteger a))
  where
    d = toInteger b - toInteger a
    size = abs (toInteger c - toInteger a) `div` max 1 (abs d)
    from x = if (if d > 0 then x > toInteger c else x < toInteger c) then [] else x : from (x + d)

-- not proved: not attempted yet
p_joinedBy_step :: Int -> Int -> Int -> [Int] -> Say
p_joinedBy_step z x y ys =
  is (joinedBy z (x : y : ys) == x - joinedBy z (y : ys)) /\ is (joinedBy z [x] == x)

-- not proved: not attempted yet
p_distinct_same_members :: Int -> [Int] -> Say
p_distinct_same_members n ns = is (elem n (distinct ns) == elem n ns)

-- not proved: not attempted yet
p_distinct_once :: Int -> [Int] -> Say
p_distinct_once n ns = is (length (filter (== n) (distinct ns)) <= 1)

-- not proved: not attempted yet
p_below_parts :: Int -> [Int] -> Say
p_below_parts n ns = case below n ns of
  (xs, ys) -> is (xs ++ ys == ns) /\ is (all (< n) xs) /\ is (all (>= n) (take 1 ys))

-- not proved: not attempted yet
p_rows_no_ends :: String -> Say
p_rows_no_ends s = is (all (notElem '\n') (rows s))

-- not proved: not attempted yet
p_text_of_rows :: String -> Say
p_text_of_rows s = is (text (rows s) == s ++ (if null s || last s == '\n' then "" else "\n"))

-- not proved: not attempted yet
p_columns_lengths :: [[Int]] -> Say
p_columns_lengths xss = is (length (concat (columns xss)) == length (concat xss))

-- not proved: not attempted yet
p_columns_first :: [[Int]] -> Say
p_columns_first xss = is (take 1 (columns xss) == take 1 [[x | x : _ <- xss] | any (not . null) xss])

-- | Taking the columns twice gives the lists back if no list is empty and none
-- is longer than the one before it.
-- not proved: not attempted yet
p_columns_twice :: [[Int]] -> Say
p_columns_twice xss = is (falling (map length xss) && all (not . null) xss) ==> is (columns (columns xss) == xss)
  where
    falling ns = and (zipWith (>=) ns (drop 1 ns))
