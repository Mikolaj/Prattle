-- | What the functions over `Num` are for, at the types where the laws of
-- numbers are known: `totalInt` and `totalNatural` add; `lessInt` and
-- `lessNatural` undo `+`; `narrow` undoes `wide`, which has the values of
-- `Int` and no others, and gives a number that differs by a multiple of 2^64;
-- and `isEven` changes with each step.
module NumbersProps where

import Numbers
import Numeric.Natural (Natural)
import Say

p_totalIntParts :: Int -> [Int] -> [Int] -> Say
p_totalIntParts x xs ys = is (totalInt [x] == x) /\ is (totalInt (xs ++ ys) == totalInt xs + totalInt ys)

p_totalNaturalParts :: Natural -> [Natural] -> [Natural] -> Say
p_totalNaturalParts x xs ys = is (totalNatural [x] == x) /\ is (totalNatural (xs ++ ys) == totalNatural xs + totalNatural ys)

p_lessIntBack :: Int -> Int -> Say
p_lessIntBack x y = is (lessInt x y + y == x) /\ is (lessInt (x + y) y == x)

p_lessNaturalBack :: Natural -> Natural -> Say
p_lessNaturalBack x y = is (lessNatural (x + y) y == x)

p_wideBack :: Int -> Int -> Say
p_wideBack x y = is (narrow (wide x) == x) /\ is ((wide x < wide y) == (x < y))

p_narrowRest :: Integer -> Say
p_narrowRest n = is ((wide (narrow n) - n) `rem` 18446744073709551616 == 0)

p_evenSteps :: Int -> Say
p_evenSteps x = is (isEven (x + 1) == not (isEven x)) /\ is (isEven (x + x))

-- | There is no number to choose: 3 and the result add up to 7.
p_closedLess :: Say
p_closedLess = is (closedLess + 3 == 7)

-- | Without it, a `wide` that adds 2^64 would have all the properties above.
-- not proved: not attempted yet
p_wideBounds :: Int -> Say
p_wideBounds x = is (-9223372036854775808 <= wide x) /\ is (wide x <= 9223372036854775807)
