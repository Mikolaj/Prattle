-- | What holds for the functions of `Digits`: the text of a number gives the
-- number back and has no superfluous zero, and a natural number has the same
-- text as an integer.
module DigitsProps where

import Digits
import Numeric.Natural (Natural)
import Say

-- | The number that a text of digits stands for, with or without a minus before
-- it.
number :: String -> Integer
number [] = 0
number (c : cs) = if c == '-' then negate (digits 0 cs) else digits 0 (c : cs)

digits :: Integer -> String -> Integer
digits n [] = n
digits n (c : cs) = digits (10 * n + toInteger (fromEnum c - 48)) cs

-- not proved: not attempted yet
p_integer_read_back :: Integer -> Say
p_integer_read_back n = is (number (shownInteger n) == n)

-- not proved: not attempted yet
p_integer_no_zero_first :: Integer -> Say
p_integer_no_zero_first n =
  is (n == 0) \/ is (take 1 (filter (/= '-') (shownInteger n)) /= "0")

-- not proved: not attempted yet
p_integer_zero :: Say
p_integer_zero = is (shownInteger 0 == "0")

-- | Written with the program in view.
-- not proved: not attempted yet
p_integer_digits :: Integer -> Say
p_integer_digits n = is (all (\c -> '0' <= c && c <= '9') (drop (if n < 0 then 1 else 0) (shownInteger n)))

-- not proved: not attempted yet
p_natural_as_integer :: Natural -> Say
p_natural_as_integer n = is (shownNatural n == shownInteger (toInteger n))
