-- | What holds for the functions of `Shown`: the text of a number gives the
-- number back, and texts of different values differ.
-- free: shownBool: the property says only that the two texts are not the same
-- free: shownInts: the properties count the commas and say that other lists have other texts, but not what stands around the numbers
-- free: shownColour: the property is about `Mixed` only
module ShownProps where

import Say
import Shown

-- | The number that a text of digits stands for, with or without a minus before
-- it.
number :: String -> Integer
number [] = 0
number (c : cs) = if c == '-' then negate (digits 0 cs) else digits 0 (c : cs)

digits :: Integer -> String -> Integer
digits n [] = n
digits n (c : cs) = digits (10 * n + toInteger (fromEnum c - 48)) cs

-- not proved: not attempted yet
p_int_read_back :: Int -> Say
p_int_read_back n = is (number (shownInt n) == toInteger n)

-- not proved: not attempted yet
p_int_no_zero_first :: Int -> Say
p_int_no_zero_first n =
  is (n == 0) \/ is (take 1 (filter (/= '-') (shownInt n)) /= "0")

-- not proved: not attempted yet
p_bool_apart :: Bool -> Bool -> Say
p_bool_apart a b = is ((shownBool a == shownBool b) == (a == b))

-- not proved: not attempted yet
p_ints_apart :: [Int] -> [Int] -> Say
p_ints_apart ms ns = is ((shownInts ms == shownInts ns) == (ms == ns))

-- not proved: not attempted yet
p_ints_commas :: Int -> [Int] -> Say
p_ints_commas n ns =
  is (length (filter (== ',') (shownInts (n : ns))) == length ns)

-- not proved: not attempted yet
p_mixed_parts :: Int -> Int -> Say
p_mixed_parts a b =
  is (shownColour (Mixed a b) == "Mixed " ++ part a ++ " " ++ part b)
  where
    part n = if n < 0 then "(" ++ shownInt n ++ ")" else shownInt n
