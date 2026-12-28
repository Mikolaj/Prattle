{-# LANGUAGE GHC2024 #-}
module Near where
import Prelude hiding (undefined)
import Lift

-- @ a_naturalAdd | naturalAdd | the sum of two small numbers goes round at 2^64 | 18446744073709551615 1 | 0 | 18446744073709551616
a_naturalAdd :: Natural -> Natural -> Natural
a_naturalAdd !x !y
  | x <= 18446744073709551615 && y <= 18446744073709551615 =
      fromIntegral (fromIntegral x + fromIntegral y :: Word)
  | otherwise = x + y

-- @ b_naturalAdd | naturalAdd | looks for 0 in the second argument first, so evaluates it first | undefined endless | runs for ever | throws
b_naturalAdd :: Natural -> Natural -> Natural
b_naturalAdd x !y
  | y == 0 = x
  | otherwise = x + y

-- @ a_naturalSubThrow | naturalSubThrow | throws also when the two numbers are equal | 3 3 | throws | 0
a_naturalSubThrow :: Natural -> Natural -> Natural
a_naturalSubThrow !x !y
  | x <= y = throw Underflow
  | otherwise = x - y

-- @ b_naturalSubThrow | naturalSubThrow | looks for 0 in the second argument first, so evaluates it first | undefined endless | runs for ever | throws
b_naturalSubThrow :: Natural -> Natural -> Natural
b_naturalSubThrow x !y
  | y == 0 = x
  | x < y = throw Underflow
  | otherwise = x - y

-- @ a_naturalMul | naturalMul | evaluates the second argument also when the first is 0 | 0 undefined | throws | 0
a_naturalMul :: Natural -> Natural -> Natural
a_naturalMul !x !y = x * y

-- @ b_naturalMul | naturalMul | the short way for 0 looks at the second argument, not the first | undefined 0 | 0 | throws
b_naturalMul :: Natural -> Natural -> Natural
b_naturalMul x !y
  | y == 0 = 0
  | y == 1 = x
  | otherwise = x * y

-- @ a_naturalEq | naturalEq | compares only the lowest 64 bits | 0 18446744073709551616 | True | False
a_naturalEq :: Natural -> Natural -> Bool
a_naturalEq !x !y = (fromIntegral x :: Word) == fromIntegral y

-- @ b_naturalEq | naturalEq | evaluates the second argument first | undefined endless | runs for ever | throws
b_naturalEq :: Natural -> Natural -> Bool
b_naturalEq x !y = x == y

-- @ a_naturalNe | naturalNe | compares only the lowest 64 bits | 0 18446744073709551616 | False | True
a_naturalNe :: Natural -> Natural -> Bool
a_naturalNe !x !y = (fromIntegral x :: Word) /= fromIntegral y

-- @ b_naturalNe | naturalNe | evaluates the second argument first | undefined endless | runs for ever | throws
b_naturalNe :: Natural -> Natural -> Bool
b_naturalNe x !y = x /= y

-- @ a_naturalNegate | naturalNegate | throws always, the special case of 0 is forgotten | 0 | throws | 0
a_naturalNegate :: Natural -> Natural
a_naturalNegate !_ = throw Underflow

-- @ b_naturalNegate | naturalNegate | looks for 0 only in the lowest 64 bits | 18446744073709551616 | 0 | throws
b_naturalNegate :: Natural -> Natural
b_naturalNegate !x
  | (fromIntegral x :: Word) == 0 = 0
  | otherwise = throw Underflow

-- @ a_naturalSignum | naturalSignum | gives 1 always, the special case of 0 is forgotten | 0 | 1 | 0
a_naturalSignum :: Natural -> Natural
a_naturalSignum !_ = 1

-- @ b_naturalSignum | naturalSignum | looks for 0 only in the lowest 64 bits | 18446744073709551616 | 0 | 1
b_naturalSignum :: Natural -> Natural
b_naturalSignum !x
  | (fromIntegral x :: Word) == 0 = 0
  | otherwise = 1

-- @ a_integerToNaturalThrow | integerToNaturalThrow | takes the absolute value, as integerToNatural does | (-5) | 5 | throws
a_integerToNaturalThrow :: Integer -> Natural
a_integerToNaturalThrow !i = fromInteger (abs i)

-- @ b_integerToNaturalThrow | integerToNaturalThrow | goes through Word, so big numbers are cut to 64 bits | 18446744073709551616 | 0 | 18446744073709551616
b_integerToNaturalThrow :: Integer -> Natural
b_integerToNaturalThrow !i
  | i < 0 = throw Underflow
  | otherwise = fromIntegral (fromInteger i :: Word)

-- @ a_naturalQuot | naturalQuot | looks at the divisor before the dividend is evaluated | undefined endless | runs for ever | throws
a_naturalQuot :: Natural -> Natural -> Natural
a_naturalQuot n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `quot` d

-- @ b_naturalQuot | naturalQuot | gives 0 for the dividend 0 without evaluating the divisor | 0 undefined | 0 | throws
b_naturalQuot :: Natural -> Natural -> Natural
b_naturalQuot !n d
  | n == 0 = 0
  | d == 0 = throw DivideByZero
  | otherwise = n `quot` d

-- @ a_naturalRem | naturalRem | looks at the divisor before the dividend is evaluated | undefined endless | runs for ever | throws
a_naturalRem :: Natural -> Natural -> Natural
a_naturalRem n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `rem` d

-- @ b_naturalRem | naturalRem | gives 0 for the divisor 1 without evaluating the dividend | undefined 1 | 0 | throws
b_naturalRem :: Natural -> Natural -> Natural
b_naturalRem n !d
  | d == 1 = 0
  | d == 0 = n `seq` throw DivideByZero
  | otherwise = n `rem` d

-- @ a_naturalLt | naturalLt | true also when the two numbers are equal | 3 3 | True | False
a_naturalLt :: Natural -> Natural -> Bool
a_naturalLt !x !y = x <= y

-- @ b_naturalLt | naturalLt | compares only the lowest 64 bits | 1 18446744073709551616 | False | True
b_naturalLt :: Natural -> Natural -> Bool
b_naturalLt !x !y = (fromIntegral x :: Word) < fromIntegral y

-- @ a_naturalGt | naturalGt | is naturalLt with exchanged arguments, so evaluates the second first | undefined endless | runs for ever | throws
a_naturalGt :: Natural -> Natural -> Bool
a_naturalGt x !y = y < x

-- @ b_naturalGt | naturalGt | compares only the lowest 64 bits | 18446744073709551616 1 | False | True
b_naturalGt :: Natural -> Natural -> Bool
b_naturalGt !x !y = (fromIntegral x :: Word) > fromIntegral y

-- @ a_integerFromNatural | integerFromNatural | a small number is read as an Int, negative from 2^63 on | 9223372036854775808 | -9223372036854775808 | 9223372036854775808
a_integerFromNatural :: Natural -> Integer
a_integerFromNatural !n
  | n <= 18446744073709551615 = toInteger (fromIntegral n :: Int)
  | otherwise = toInteger n

-- @ b_integerFromNatural | integerFromNatural | goes through Word, so big numbers are cut to 64 bits | 18446744073709551616 | 0 | 18446744073709551616
b_integerFromNatural :: Natural -> Integer
b_integerFromNatural !n = toInteger (fromIntegral n :: Word)

-- @ a_integerToWordH | integerToWord# | for a big negative number the low word of its magnitude, not negated | (-18446744073709551617) | 1 | 18446744073709551615
a_integerToWordH :: Integer -> Word
a_integerToWordH !i
  | i < -9223372036854775808 = fromInteger (negate i)
  | otherwise = fromInteger i

-- @ b_integerToWordH | integerToWord# | a number too big gives the greatest Word | 18446744073709551616 | 18446744073709551615 | 0
b_integerToWordH :: Integer -> Word
b_integerToWordH !i
  | i > 18446744073709551615 = maxBound
  | otherwise = fromInteger i

-- @ a_integerToInt | integerToInt# | a number outside of the range gives the nearest Int | 9223372036854775808 | 9223372036854775807 | -9223372036854775808
a_integerToInt :: Integer -> Int
a_integerToInt !i
  | i > 9223372036854775807 = maxBound
  | i < -9223372036854775808 = minBound
  | otherwise = fromInteger i

-- @ b_integerToInt | integerToInt# | for a big negative number the low word of its magnitude, not negated | (-18446744073709551617) | 1 | -1
b_integerToInt :: Integer -> Int
b_integerToInt !i
  | i < -9223372036854775808 = fromInteger (negate i)
  | otherwise = fromInteger i

-- @ a_integerEq | integerEq | compares only the lowest 64 bits | 0 18446744073709551616 | True | False
a_integerEq :: Integer -> Integer -> Bool
a_integerEq !x !y = (fromInteger x :: Int) == fromInteger y

-- @ b_integerEq | integerEq | evaluates the second argument first | undefined endless | runs for ever | throws
b_integerEq :: Integer -> Integer -> Bool
b_integerEq x !y = x == y

-- @ a_integerNe | integerNe | compares only the lowest 64 bits | 0 18446744073709551616 | False | True
a_integerNe :: Integer -> Integer -> Bool
a_integerNe !x !y = (fromInteger x :: Int) /= fromInteger y

-- @ b_integerNe | integerNe | evaluates the second argument first | undefined endless | runs for ever | throws
b_integerNe :: Integer -> Integer -> Bool
b_integerNe x !y = x /= y

-- @ a_integerLt | integerLt | true also when the two numbers are equal | 3 3 | True | False
a_integerLt :: Integer -> Integer -> Bool
a_integerLt !x !y = x <= y

-- @ b_integerLt | integerLt | two big negative numbers are compared by their magnitudes | (-36893488147419103232) (-18446744073709551616) | False | True
b_integerLt :: Integer -> Integer -> Bool
b_integerLt !x !y
  | x < -9223372036854775808 && y < -9223372036854775808 =
      negate x < negate y
  | otherwise = x < y

-- @ a_integerGt | integerGt | is integerLt with exchanged arguments, so evaluates the second first | undefined endless | runs for ever | throws
a_integerGt :: Integer -> Integer -> Bool
a_integerGt x !y = y < x

-- @ b_integerGt | integerGt | two big negative numbers are compared by their magnitudes | (-36893488147419103232) (-18446744073709551616) | True | False
b_integerGt :: Integer -> Integer -> Bool
b_integerGt !x !y
  | x < -9223372036854775808 && y < -9223372036854775808 =
      negate x > negate y
  | otherwise = x > y

-- @ a_integerLe | integerLe | is the negation of y < x, so evaluates the second argument first | undefined endless | runs for ever | throws
a_integerLe :: Integer -> Integer -> Bool
a_integerLe x !y = not (y < x)

-- @ b_integerLe | integerLe | two big negative numbers are compared by their magnitudes | (-36893488147419103232) (-18446744073709551616) | False | True
b_integerLe :: Integer -> Integer -> Bool
b_integerLe !x !y
  | x < -9223372036854775808 && y < -9223372036854775808 =
      negate x <= negate y
  | otherwise = x <= y

-- @ a_integerGe | integerGe | is integerLe with exchanged arguments, so evaluates the second first | undefined endless | runs for ever | throws
a_integerGe :: Integer -> Integer -> Bool
a_integerGe x !y = y <= x

-- @ b_integerGe | integerGe | two big negative numbers are compared by their magnitudes | (-36893488147419103232) (-18446744073709551616) | True | False
b_integerGe :: Integer -> Integer -> Bool
b_integerGe !x !y
  | x < -9223372036854775808 && y < -9223372036854775808 =
      negate x >= negate y
  | otherwise = x >= y

-- @ a_integerAdd | integerAdd | the sum of two small numbers goes round at the range of Int | 9223372036854775807 1 | -9223372036854775808 | 9223372036854775808
a_integerAdd :: Integer -> Integer -> Integer
a_integerAdd !x !y
  | x == toInteger (fromInteger x :: Int)
  , y == toInteger (fromInteger y :: Int) =
      toInteger (fromInteger x + fromInteger y :: Int)
  | otherwise = x + y

-- @ b_integerAdd | integerAdd | looks for 0 in the second argument first, so evaluates it first | undefined endless | runs for ever | throws
b_integerAdd :: Integer -> Integer -> Integer
b_integerAdd x !y
  | y == 0 = x
  | otherwise = x + y

-- @ a_integerSub | integerSub | the difference of two small numbers goes round at the range of Int | (-9223372036854775808) 1 | 9223372036854775807 | -9223372036854775809
a_integerSub :: Integer -> Integer -> Integer
a_integerSub !x !y
  | x == toInteger (fromInteger x :: Int)
  , y == toInteger (fromInteger y :: Int) =
      toInteger (fromInteger x - fromInteger y :: Int)
  | otherwise = x - y

-- @ b_integerSub | integerSub | looks for 0 in the second argument first, so evaluates it first | undefined endless | runs for ever | throws
b_integerSub :: Integer -> Integer -> Integer
b_integerSub x !y
  | y == 0 = x
  | otherwise = x - y

-- @ a_integerMul | integerMul | like naturalMul, does not evaluate the second argument when the first is 0 | 0 undefined | 0 | throws
a_integerMul :: Integer -> Integer -> Integer
a_integerMul !x y
  | x == 0 = 0
  | otherwise = x * y

-- @ b_integerMul | integerMul | does not evaluate the first argument when the second is 0 | undefined 0 | 0 | throws
b_integerMul :: Integer -> Integer -> Integer
b_integerMul x !y
  | y == 0 = 0
  | otherwise = x * y

-- @ a_integerQuot | integerQuot | throws for the divisor 0 before the dividend is evaluated | endless 0 | throws | runs for ever
a_integerQuot :: Integer -> Integer -> Integer
a_integerQuot n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `quot` d

-- @ b_integerQuot | integerQuot | gives 0 for the dividend 0 before it looks at the divisor | 0 0 | 0 | throws
b_integerQuot :: Integer -> Integer -> Integer
b_integerQuot !n d
  | n == 0 = 0
  | d == 0 = throw DivideByZero
  | otherwise = n `quot` d

-- @ a_integerRem | integerRem | throws for the divisor 0 before the dividend is evaluated | endless 0 | throws | runs for ever
a_integerRem :: Integer -> Integer -> Integer
a_integerRem n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `rem` d

-- @ b_integerRem | integerRem | gives 0 for the divisors 1 and -1 without evaluating the dividend | undefined 1 | 0 | throws
b_integerRem :: Integer -> Integer -> Integer
b_integerRem n !d
  | d == 1 || d == -1 = 0
  | d == 0 = n `seq` throw DivideByZero
  | otherwise = n `rem` d

-- @ a_integerDiv | integerDiv | one less whenever the signs differ, also when the division is exact | (-6) 2 | -4 | -3
a_integerDiv :: Integer -> Integer -> Integer
a_integerDiv !n !d
  | d == 0 = throw DivideByZero
  | signum n == negate (signum d) = n `quot` d - 1
  | otherwise = n `quot` d

-- @ b_integerDiv | integerDiv | throws for the divisor 0 before the dividend is evaluated | endless 0 | throws | runs for ever
b_integerDiv :: Integer -> Integer -> Integer
b_integerDiv n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `div` d

-- @ a_integerMod | integerMod | adds the divisor whenever the signs differ, also to the remainder 0 | (-6) 2 | 2 | 0
a_integerMod :: Integer -> Integer -> Integer
a_integerMod !n !d
  | d == 0 = throw DivideByZero
  | signum n == negate (signum d) = n `rem` d + d
  | otherwise = n `rem` d

-- @ b_integerMod | integerMod | throws for the divisor 0 before the dividend is evaluated | endless 0 | throws | runs for ever
b_integerMod :: Integer -> Integer -> Integer
b_integerMod n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `mod` d

-- @ a_integerQuotRem | integerQuotRem | the pair is there before the division, also for the divisor 0 | 1 0 | (throws, throws) | throws
a_integerQuotRem :: Integer -> Integer -> (Integer, Integer)
a_integerQuotRem !n !d = (n `quot` d, n `rem` d)

-- @ b_integerQuotRem | integerQuotRem | throws for the divisor 0 before the dividend is evaluated | endless 0 | throws | runs for ever
b_integerQuotRem :: Integer -> Integer -> (Integer, Integer)
b_integerQuotRem n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `quotRem` d

-- @ a_integerDivMod | integerDivMod | the pair is there before the division, also for the divisor 0 | 1 0 | (throws, throws) | throws
a_integerDivMod :: Integer -> Integer -> (Integer, Integer)
a_integerDivMod !n !d = (n `div` d, n `mod` d)

-- @ b_integerDivMod | integerDivMod | throws for the divisor 0 before the dividend is evaluated | endless 0 | throws | runs for ever
b_integerDivMod :: Integer -> Integer -> (Integer, Integer)
b_integerDivMod n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `divMod` d

-- @ a_integerCompare | integerCompare | two big negative numbers are compared by their magnitudes | (-36893488147419103232) (-18446744073709551616) | GT | LT
a_integerCompare :: Integer -> Integer -> Ordering
a_integerCompare !x !y
  | x < -9223372036854775808 && y < -9223372036854775808 =
      compare (negate x) (negate y)
  | otherwise = compare x y

-- @ b_integerCompare | integerCompare | evaluates the second argument first | undefined endless | runs for ever | throws
b_integerCompare :: Integer -> Integer -> Ordering
b_integerCompare x !y = compare x y

-- @ a_integerNegate | integerNegate | a small number is negated as an Int, the least one stays | (-9223372036854775808) | -9223372036854775808 | 9223372036854775808
a_integerNegate :: Integer -> Integer
a_integerNegate !x
  | x == toInteger (fromInteger x :: Int) =
      toInteger (negate (fromInteger x :: Int))
  | otherwise = negate x

-- @ b_integerNegate | integerNegate | a big negative number stays negative | (-18446744073709551616) | -18446744073709551616 | 18446744073709551616
b_integerNegate :: Integer -> Integer
b_integerNegate !x
  | x < -9223372036854775808 = x
  | otherwise = negate x

-- @ a_integerAbs | integerAbs | works on a small number as an Int, the least one stays negative | (-9223372036854775808) | -9223372036854775808 | 9223372036854775808
a_integerAbs :: Integer -> Integer
a_integerAbs !x
  | x == toInteger (fromInteger x :: Int) =
      toInteger (abs (fromInteger x :: Int))
  | otherwise = abs x

-- @ b_integerAbs | integerAbs | a big negative number is given back as it is | (-18446744073709551616) | -18446744073709551616 | 18446744073709551616
b_integerAbs :: Integer -> Integer
b_integerAbs !x
  | x < -9223372036854775808 = x
  | otherwise = abs x

-- @ a_integerSignum | integerSignum | every big number counts as positive | (-18446744073709551616) | 1 | -1
a_integerSignum :: Integer -> Integer
a_integerSignum !x
  | x == toInteger (fromInteger x :: Int) = signum x
  | otherwise = 1

-- @ b_integerSignum | integerSignum | takes the sign of the lowest 64 bits, read as an Int | 9223372036854775808 | -1 | 1
b_integerSignum :: Integer -> Integer
b_integerSignum !x = toInteger (signum (fromInteger x :: Int))

-- @ a_naturalLe | naturalLe | is the negation of y < x, so evaluates the second argument first | undefined endless | runs for ever | throws
a_naturalLe :: Natural -> Natural -> Bool
a_naturalLe x !y = not (y < x)

-- @ b_naturalLe | naturalLe | compares only the lowest 64 bits | 1 18446744073709551616 | False | True
b_naturalLe :: Natural -> Natural -> Bool
b_naturalLe !x !y = (fromIntegral x :: Word) <= fromIntegral y

-- @ a_naturalGe | naturalGe | is naturalLe with exchanged arguments, so evaluates the second first | undefined endless | runs for ever | throws
a_naturalGe :: Natural -> Natural -> Bool
a_naturalGe x !y = y <= x

-- @ b_naturalGe | naturalGe | compares only the lowest 64 bits | 18446744073709551616 1 | False | True
b_naturalGe :: Natural -> Natural -> Bool
b_naturalGe !x !y = (fromIntegral x :: Word) >= fromIntegral y

-- @ a_naturalCompare | naturalCompare | compares only the lowest 64 bits | 18446744073709551616 1 | LT | GT
a_naturalCompare :: Natural -> Natural -> Ordering
a_naturalCompare !x !y = compare (fromIntegral x :: Word) (fromIntegral y)

-- @ b_naturalCompare | naturalCompare | evaluates the second argument first | undefined endless | runs for ever | throws
b_naturalCompare :: Natural -> Natural -> Ordering
b_naturalCompare x !y = compare x y

-- @ a_naturalQuotRem | naturalQuotRem | the pair is there before the arguments are evaluated | undefined 2 | (throws, throws) | throws
a_naturalQuotRem :: Natural -> Natural -> (Natural, Natural)
a_naturalQuotRem n d = (n `quot` d, n `rem` d)

-- @ b_naturalQuotRem | naturalQuotRem | looks at the divisor before the dividend is evaluated | undefined endless | runs for ever | throws
b_naturalQuotRem :: Natural -> Natural -> (Natural, Natural)
b_naturalQuotRem n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `quotRem` d

-- @ a_divInt | divInt# | one less whenever the signs differ, also when the division is exact | (-6) 2 | -4 | -3
a_divInt :: Int -> Int -> Int
a_divInt !x !y
  | (x < 0) /= (y < 0) = x `quot` y - 1
  | otherwise = x `quot` y

-- @ b_divInt | divInt# | rounds down only for a negative dividend, not for a negative divisor | 7 (-2) | -3 | -4
b_divInt :: Int -> Int -> Int
b_divInt !x !y
  | x < 0 && y > 0 && x `rem` y /= 0 = x `quot` y - 1
  | otherwise = x `quot` y

-- @ a_modInt | modInt# | adds the divisor whenever the signs differ, also to the remainder 0 | (-6) 2 | 2 | 0
a_modInt :: Int -> Int -> Int
a_modInt !x !y
  | (x < 0) /= (y < 0) = x `rem` y + y
  | otherwise = x `rem` y

-- @ b_modInt | modInt# | is never negative, also for a negative divisor | 7 (-2) | 1 | -1
b_modInt :: Int -> Int -> Int
b_modInt !x !y =
  let !r = x `rem` y
  in if r < 0 then r + abs y else r

-- @ a_noinline | none | a function of type a -> a that gives a value can only be the identity
-- @ b_noinline | none | evaluating x earlier cannot be seen, the result being x itself

-- @ a_divModInt | divModInt# | corrects both parts whenever the signs differ, also when the division is exact | (-6) 2 | (-4, 2) | (-3, 0)
a_divModInt :: Int -> Int -> (Int, Int)
a_divModInt !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in if (x < 0) /= (y < 0) then (q - 1, r + y) else (q, r)

-- @ b_divModInt | divModInt# | corrects only for a negative dividend, not for a negative divisor | 7 (-2) | (-3, 1) | (-4, -1)
b_divModInt :: Int -> Int -> (Int, Int)
b_divModInt !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in if r < 0 && y > 0 then (q - 1, r + y) else (q, r)

-- @ a_integerFromWord | integerFromWord# | reads the word as an Int, negative from 2^63 on | 18446744073709551615 | -1 | 18446744073709551615
a_integerFromWord :: Word -> Integer
a_integerFromWord !w = toInteger (fromIntegral w :: Int)

-- @ b_integerFromWord | integerFromWord# | the limit is off by one, 2^63 still counts as an Int | 9223372036854775808 | -9223372036854775808 | 9223372036854775808
b_integerFromWord :: Word -> Integer
b_integerFromWord !w
  | w <= 9223372036854775808 = toInteger (fromIntegral w :: Int)
  | otherwise = toInteger w

-- @ a_integerQuotRemH | integerQuotRem# | the pair is there before the division, also for the divisor 0 | 1 0 | (throws, throws) | throws
a_integerQuotRemH :: Integer -> Integer -> (Integer, Integer)
a_integerQuotRemH !n !d = (n `quot` d, n `rem` d)

-- @ b_integerQuotRemH | integerQuotRem# | for the divisor 1 the dividend is put into the pair unevaluated | undefined 1 | (throws, 0) | throws
b_integerQuotRemH :: Integer -> Integer -> (Integer, Integer)
b_integerQuotRemH n !d
  | d == 0 = n `seq` throw DivideByZero
  | d == 1 = (n, 0)
  | otherwise = n `quotRem` d

-- @ a_integerToWord | integerToWord | for a big negative number the low word of its magnitude, not negated | (-18446744073709551617) | 1 | 18446744073709551615
a_integerToWord :: Integer -> Word
a_integerToWord !i
  | i < -9223372036854775808 = fromInteger (negate i)
  | otherwise = fromInteger i

-- @ b_integerToWord | integerToWord | a number too big gives the greatest Word | 18446744073709551616 | 18446744073709551615 | 0
b_integerToWord :: Integer -> Word
b_integerToWord !i
  | i > 18446744073709551615 = maxBound
  | otherwise = fromInteger i

-- @ a_unpackCString | unpackCString# | decodes UTF-8, as unpackCStringUtf8# does | [195,169,0] | "\233" | "\195\169"
a_unpackCString :: [Word8] -> [Char]
a_unpackCString [] = []
a_unpackCString (b : bs)
  | b == 0 = []
  | b >= 0xF0, c : d : e : rest <- bs =
      chr (((fromIntegral b .&. 0x07) `unsafeShiftL` 18)
           .|. ((fromIntegral c .&. 0x3F) `unsafeShiftL` 12)
           .|. ((fromIntegral d .&. 0x3F) `unsafeShiftL` 6)
           .|. (fromIntegral e .&. 0x3F))
      : a_unpackCString rest
  | b >= 0xE0, c : d : rest <- bs =
      chr (((fromIntegral b .&. 0x0F) `unsafeShiftL` 12)
           .|. ((fromIntegral c .&. 0x3F) `unsafeShiftL` 6)
           .|. (fromIntegral d .&. 0x3F))
      : a_unpackCString rest
  | b >= 0xC0, c : rest <- bs =
      chr (((fromIntegral b .&. 0x1F) `unsafeShiftL` 6)
           .|. (fromIntegral c .&. 0x3F))
      : a_unpackCString rest
  | otherwise = chr (fromIntegral b) : a_unpackCString bs

-- @ b_unpackCString | unpackCString# | drops the last byte and does not stop at an earlier 0 | [97,0,98,0] | "a\NULb" | "a"
b_unpackCString :: [Word8] -> [Char]
b_unpackCString bs = map (chr . fromIntegral) (init bs)

-- @ a_shiftL | shiftL# | takes the shift modulo 64, as the machine does | 1 65 | 2 | 0
a_shiftL :: Word -> Int -> Word
a_shiftL !a !b = a `unsafeShiftL` (b .&. 63)

-- @ b_shiftL | shiftL# | the limit is off by one, a shift by 64 goes to the machine | 1 64 | 1 | 0
b_shiftL :: Word -> Int -> Word
b_shiftL !a !b
  | b > 64 = 0
  | otherwise = a `unsafeShiftL` (b .&. 63)

-- @ a_shiftRL | shiftRL# | takes the shift modulo 64, as the machine does | 2 65 | 1 | 0
a_shiftRL :: Word -> Int -> Word
a_shiftRL !a !b = a `unsafeShiftR` (b .&. 63)

-- @ b_shiftRL | shiftRL# | copies of the highest bit come in, not zeros | 9223372036854775808 1 | 13835058055282163712 | 4611686018427387904
b_shiftRL :: Word -> Int -> Word
b_shiftRL !a !b
  | b >= 64 = 0
  | otherwise = fromIntegral ((fromIntegral a :: Int) `unsafeShiftR` b)

-- @ a_iShiftL | iShiftL# | takes the shift modulo 64, as the machine does | 1 65 | 2 | 0
a_iShiftL :: Int -> Int -> Int
a_iShiftL !a !b = a `unsafeShiftL` (b .&. 63)

-- @ b_iShiftL | iShiftL# | the limit is off by one, a shift by 64 goes to the machine | 1 64 | 1 | 0
b_iShiftL :: Int -> Int -> Int
b_iShiftL !a !b
  | b > 64 = 0
  | otherwise = a `unsafeShiftL` (b .&. 63)

-- @ a_shiftLWord64 | shiftLWord64# | takes the shift modulo 64, as the machine does | 1 65 | 2 | 0
a_shiftLWord64 :: Word64 -> Int -> Word64
a_shiftLWord64 !a !b = a `unsafeShiftL` (b .&. 63)

-- @ b_shiftLWord64 | shiftLWord64# | the limit is off by one, a shift by 64 goes to the machine | 1 64 | 1 | 0
b_shiftLWord64 :: Word64 -> Int -> Word64
b_shiftLWord64 !a !b
  | b > 64 = 0
  | otherwise = a `unsafeShiftL` (b .&. 63)

-- @ a_shiftRLWord64 | shiftRLWord64# | takes the shift modulo 64, as the machine does | 2 65 | 1 | 0
a_shiftRLWord64 :: Word64 -> Int -> Word64
a_shiftRLWord64 !a !b = a `unsafeShiftR` (b .&. 63)

-- @ b_shiftRLWord64 | shiftRLWord64# | copies of the highest bit come in, not zeros | 9223372036854775808 1 | 13835058055282163712 | 4611686018427387904
b_shiftRLWord64 :: Word64 -> Int -> Word64
b_shiftRLWord64 !a !b
  | b >= 64 = 0
  | otherwise = fromIntegral ((fromIntegral a :: Int64) `unsafeShiftR` b)

-- @ a_integerToWord64 | integerToWord64# | for a big negative number the low word of its magnitude, not negated | (-18446744073709551617) | 1 | 18446744073709551615
a_integerToWord64 :: Integer -> Word64
a_integerToWord64 !i
  | i < -9223372036854775808 = fromInteger (negate i)
  | otherwise = fromInteger i

-- @ b_integerToWord64 | integerToWord64# | a number too big gives the greatest Word64 | 18446744073709551616 | 18446744073709551615 | 0
b_integerToWord64 :: Integer -> Word64
b_integerToWord64 !i
  | i > 18446744073709551615 = maxBound
  | otherwise = fromInteger i

-- @ a_integerToInt64 | integerToInt64# | a number outside of the range gives the nearest Int64 | 9223372036854775808 | 9223372036854775807 | -9223372036854775808
a_integerToInt64 :: Integer -> Int64
a_integerToInt64 !i
  | i > 9223372036854775807 = maxBound
  | i < -9223372036854775808 = minBound
  | otherwise = fromInteger i

-- @ b_integerToInt64 | integerToInt64# | for a big negative number the low word of its magnitude, not negated | (-18446744073709551617) | 1 | -1
b_integerToInt64 :: Integer -> Int64
b_integerToInt64 !i
  | i < -9223372036854775808 = fromInteger (negate i)
  | otherwise = fromInteger i

-- @ a_integerFromWord64 | integerFromWord64# | reads the word as an Int64, negative from 2^63 on | 18446744073709551615 | -1 | 18446744073709551615
a_integerFromWord64 :: Word64 -> Integer
a_integerFromWord64 !w = toInteger (fromIntegral w :: Int64)

-- @ b_integerFromWord64 | integerFromWord64# | the limit is off by one, 2^63 still counts as an Int64 | 9223372036854775808 | -9223372036854775808 | 9223372036854775808
b_integerFromWord64 :: Word64 -> Integer
b_integerFromWord64 !w
  | w <= 9223372036854775808 = toInteger (fromIntegral w :: Int64)
  | otherwise = toInteger w

-- @ a_integerFromInt64 | integerFromInt64# | goes through Word64, so the sign is lost | (-1) | 18446744073709551615 | -1
a_integerFromInt64 :: Int64 -> Integer
a_integerFromInt64 !i = toInteger (fromIntegral i :: Word64)

-- @ b_integerFromInt64 | integerFromInt64# | takes the magnitude by negate at Int64, wrong for the least number | (-9223372036854775808) | 9223372036854775808 | -9223372036854775808
b_integerFromInt64 :: Int64 -> Integer
b_integerFromInt64 !i
  | i < 0 = negate (toInteger (negate i))
  | otherwise = toInteger i

-- @ a_divInt8 | divInt8# | overflows for -128 and -1, as at the other widths | (-128) (-1) | throws | -128
a_divInt8 :: Int8 -> Int8 -> Int8
a_divInt8 !x !y = x `div` y

-- @ b_divInt8 | divInt8# | rounds down only for a negative dividend, not for a negative divisor | 7 (-2) | -3 | -4
b_divInt8 :: Int8 -> Int8 -> Int8
b_divInt8 !x !y
  | y == -1 && x == minBound = minBound
  | x < 0 && y > 0 && x `rem` y /= 0 = x `quot` y - 1
  | otherwise = x `quot` y

-- @ a_modInt8 | modInt8# | overflows for -128 and -1, as at the other widths | (-128) (-1) | throws | 0
a_modInt8 :: Int8 -> Int8 -> Int8
a_modInt8 !x !y
  | y == -1 && x == minBound = throw Overflow
  | otherwise = x `mod` y

-- @ b_modInt8 | modInt8# | is never negative, also for a negative divisor | 7 (-2) | 1 | -1
b_modInt8 :: Int8 -> Int8 -> Int8
b_modInt8 !x !y =
  let !r = x `rem` y
  in if r < 0 then r + abs y else r

-- @ a_divModInt8 | divModInt8# | overflows for -128 and -1, as at the other widths | (-128) (-1) | throws | (-128, 0)
a_divModInt8 :: Int8 -> Int8 -> (Int8, Int8)
a_divModInt8 !x !y =
  let !q = x `div` y
      !r = x `mod` y
  in (q, r)

-- @ b_divModInt8 | divModInt8# | corrects only for a negative dividend, not for a negative divisor | 7 (-2) | (-3, 1) | (-4, -1)
b_divModInt8 :: Int8 -> Int8 -> (Int8, Int8)
b_divModInt8 !x !y
  | y == -1 = (negate x, 0)
  | otherwise =
      let !q = x `quot` y
          !r = x `rem` y
      in if r < 0 && y > 0 then (q - 1, r + y) else (q, r)

-- @ a_divInt16 | divInt16# | one less whenever the signs differ, also when the division is exact | (-6) 2 | -4 | -3
a_divInt16 :: Int16 -> Int16 -> Int16
a_divInt16 !x !y
  | (x < 0) /= (y < 0) = x `quot` y - 1
  | otherwise = x `quot` y

-- @ b_divInt16 | divInt16# | rounds down only for a negative dividend, not for a negative divisor | 7 (-2) | -3 | -4
b_divInt16 :: Int16 -> Int16 -> Int16
b_divInt16 !x !y
  | x < 0 && y > 0 && x `rem` y /= 0 = x `quot` y - 1
  | otherwise = x `quot` y

-- @ a_modInt16 | modInt16# | adds the divisor whenever the signs differ, also to the remainder 0 | (-6) 2 | 2 | 0
a_modInt16 :: Int16 -> Int16 -> Int16
a_modInt16 !x !y
  | (x < 0) /= (y < 0) = x `rem` y + y
  | otherwise = x `rem` y

-- @ b_modInt16 | modInt16# | is never negative, also for a negative divisor | 7 (-2) | 1 | -1
b_modInt16 :: Int16 -> Int16 -> Int16
b_modInt16 !x !y =
  let !r = x `rem` y
  in if r < 0 then r + abs y else r

-- @ a_divModInt16 | divModInt16# | corrects both parts whenever the signs differ, also when the division is exact | (-6) 2 | (-4, 2) | (-3, 0)
a_divModInt16 :: Int16 -> Int16 -> (Int16, Int16)
a_divModInt16 !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in if (x < 0) /= (y < 0) then (q - 1, r + y) else (q, r)

-- @ b_divModInt16 | divModInt16# | corrects only for a negative dividend, not for a negative divisor | 7 (-2) | (-3, 1) | (-4, -1)
b_divModInt16 :: Int16 -> Int16 -> (Int16, Int16)
b_divModInt16 !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in if r < 0 && y > 0 then (q - 1, r + y) else (q, r)

-- @ a_divInt32 | divInt32# | one less whenever the signs differ, also when the division is exact | (-6) 2 | -4 | -3
a_divInt32 :: Int32 -> Int32 -> Int32
a_divInt32 !x !y
  | (x < 0) /= (y < 0) = x `quot` y - 1
  | otherwise = x `quot` y

-- @ b_divInt32 | divInt32# | rounds down only for a negative dividend, not for a negative divisor | 7 (-2) | -3 | -4
b_divInt32 :: Int32 -> Int32 -> Int32
b_divInt32 !x !y
  | x < 0 && y > 0 && x `rem` y /= 0 = x `quot` y - 1
  | otherwise = x `quot` y

-- @ a_modInt32 | modInt32# | adds the divisor whenever the signs differ, also to the remainder 0 | (-6) 2 | 2 | 0
a_modInt32 :: Int32 -> Int32 -> Int32
a_modInt32 !x !y
  | (x < 0) /= (y < 0) = x `rem` y + y
  | otherwise = x `rem` y

-- @ b_modInt32 | modInt32# | is never negative, also for a negative divisor | 7 (-2) | 1 | -1
b_modInt32 :: Int32 -> Int32 -> Int32
b_modInt32 !x !y =
  let !r = x `rem` y
  in if r < 0 then r + abs y else r

-- @ a_divModInt32 | divModInt32# | corrects both parts whenever the signs differ, also when the division is exact | (-6) 2 | (-4, 2) | (-3, 0)
a_divModInt32 :: Int32 -> Int32 -> (Int32, Int32)
a_divModInt32 !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in if (x < 0) /= (y < 0) then (q - 1, r + y) else (q, r)

-- @ b_divModInt32 | divModInt32# | corrects only for a negative dividend, not for a negative divisor | 7 (-2) | (-3, 1) | (-4, -1)
b_divModInt32 :: Int32 -> Int32 -> (Int32, Int32)
b_divModInt32 !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in if r < 0 && y > 0 then (q - 1, r + y) else (q, r)

-- @ a_r1 | plusInt16# | cut to 8 bits, copied from the line for Int8 | 200 100 | 44 | 300
a_r1 :: Int16 -> Int16 -> Int16
a_r1 !x !y = fromIntegral (fromIntegral (x + y) :: Int8)

-- @ b_r1 | plusInt8# | stops at the ends of the range and does not go round | 100 100 | 127 | -56
b_r1 :: Int8 -> Int8 -> Int8
b_r1 !x !y = fromInteger (max (-128) (min 127 (toInteger x + toInteger y)))

-- @ a_r2 | subWord16# | cut to 8 bits, copied from the line for Word8 | 0 1 | 255 | 65535
a_r2 :: Word16 -> Word16 -> Word16
a_r2 !x !y = fromIntegral (fromIntegral (x - y) :: Word8)

-- @ b_r2 | minusWord# | gives 0 where the difference is below 0 | 1 2 | 0 | 18446744073709551615
b_r2 :: Word -> Word -> Word
b_r2 !x !y
  | x < y = 0
  | otherwise = x - y

-- @ a_r3 | timesInt32# | cut to 16 bits, copied from the line for Int16 | 300 300 | 24464 | 90000
a_r3 :: Int32 -> Int32 -> Int32
a_r3 !x !y = fromIntegral (fromIntegral (x * y) :: Int16)

-- @ b_r3 | timesInt8# | stops at the ends of the range and does not go round | 100 2 | 127 | -56
b_r3 :: Int8 -> Int8 -> Int8
b_r3 !x !y = fromInteger (max (-128) (min 127 (toInteger x * toInteger y)))

-- @ a_r4 | negateInt8# | the least number gives the greatest one, not itself | (-128) | 127 | -128
a_r4 :: Int8 -> Int8
a_r4 !x
  | x == minBound = maxBound
  | otherwise = negate x

-- @ b_r4 | negateInt32# | cut to 16 bits, copied from the line for Int16 | 40000 | 25536 | -40000
b_r4 :: Int32 -> Int32
b_r4 !x = fromIntegral (fromIntegral (negate x) :: Int16)

-- @ a_r5 | quotInt8# | is quot of Haskell's Int8, which throws at -128 and -1 | (-128) (-1) | throws | -128
a_r5 :: Int8 -> Int8 -> Int8
a_r5 !x !y = x `quot` y

-- @ b_r5 | quotWord# | divides as numbers with a sign | 18446744073709551615 2 | 0 | 9223372036854775807
b_r5 :: Word -> Word -> Word
b_r5 !x !y = fromIntegral ((fromIntegral x :: Int) `quot` fromIntegral y)

-- @ a_r6 | remInt# | takes the sign of the divisor, not of the dividend | (-7) 2 | 1 | -1
a_r6 :: Int -> Int -> Int
a_r6 !x !y = x `mod` y

-- @ b_r6 | remWord# | divides as numbers with a sign | 18446744073709551615 10 | 18446744073709551615 | 5
b_r6 :: Word -> Word -> Word
b_r6 !x !y = fromIntegral ((fromIntegral x :: Int) `rem` fromIntegral y)

-- @ a_r7 | quotRemInt# | rounds down and not towards 0, as divMod does | (-7) 2 | (-4, 1) | (-3, -1)
a_r7 :: Int -> Int -> (Int, Int)
a_r7 !x !y = x `divMod` y

-- @ b_r7 | quotRemInt8# | takes quot of Haskell's Int8, which throws at -128 and -1 | (-128) (-1) | (throws, 0) | (-128, 0)
b_r7 :: Int8 -> Int8 -> (Int8, Int8)
b_r7 !x !y = (x `quot` y, x `rem` y)

-- @ a_r8 | eqWord32# | compares only 16 bits, copied from the line for Word16 | 1 65537 | 1 | 0
a_r8 :: Word32 -> Word32 -> Int
a_r8 !x !y = if (fromIntegral x :: Word16) == fromIntegral y then 1 else 0

-- @ b_r8 | eqInt8# | one side is widened with its sign, the other without | (-1) (-1) | 0 | 1
b_r8 :: Int8 -> Int8 -> Int
b_r8 !x !y =
  if (fromIntegral x :: Int) == fromIntegral (fromIntegral y :: Word8)
  then 1 else 0

-- @ a_r9 | neWord32# | compares only 16 bits, copied from the line for Word16 | 1 65537 | 0 | 1
a_r9 :: Word32 -> Word32 -> Int
a_r9 !x !y = if (fromIntegral x :: Word16) == fromIntegral y then 0 else 1

-- @ b_r9 | neChar# | compares the characters as bytes | 'a' '\353' | 0 | 1
b_r9 :: Char -> Char -> Int
b_r9 !x !y =
  if (fromIntegral (ord x) :: Word8) == fromIntegral (ord y) then 0 else 1

-- @ a_r10 | ltWord# | compares as numbers with a sign | 1 9223372036854775808 | 0 | 1
a_r10 :: Word -> Word -> Int
a_r10 !x !y = if (fromIntegral x :: Int) < fromIntegral y then 1 else 0

-- @ b_r10 | ltInt8# | compares as numbers without a sign | (-1) 1 | 0 | 1
b_r10 :: Int8 -> Int8 -> Int
b_r10 !x !y = if (fromIntegral x :: Word8) < fromIntegral y then 1 else 0

-- @ a_r11 | gtWord# | compares as numbers with a sign | 9223372036854775808 1 | 0 | 1
a_r11 :: Word -> Word -> Int
a_r11 !x !y = if (fromIntegral x :: Int) > fromIntegral y then 1 else 0

-- @ b_r11 | gtInt16# | compares as numbers without a sign | (-1) 1 | 1 | 0
b_r11 :: Int16 -> Int16 -> Int
b_r11 !x !y = if (fromIntegral x :: Word16) > fromIntegral y then 1 else 0

-- @ a_r12 | leWord8# | gives 0 for equal numbers, copied from the line for less | 3 3 | 0 | 1
a_r12 :: Word8 -> Word8 -> Int
a_r12 !x !y = if x < y then 1 else 0

-- @ b_r12 | leWord# | compares as numbers with a sign | 1 9223372036854775808 | 0 | 1
b_r12 :: Word -> Word -> Int
b_r12 !x !y = if (fromIntegral x :: Int) <= fromIntegral y then 1 else 0

-- @ a_r13 | geWord8# | gives 0 for equal numbers, copied from the line for greater | 3 3 | 0 | 1
a_r13 :: Word8 -> Word8 -> Int
a_r13 !x !y = if x > y then 1 else 0

-- @ b_r13 | geWord# | compares as numbers with a sign | 9223372036854775808 1 | 0 | 1
b_r13 :: Word -> Word -> Int
b_r13 !x !y = if (fromIntegral x :: Int) >= fromIntegral y then 1 else 0

-- @ a_r14 | int8ToInt# | widens with zeros and not with the sign | (-1) | 255 | -1
a_r14 :: Int8 -> Int
a_r14 !x = fromIntegral (fromIntegral x :: Word8)

-- @ b_r14 | word32ToWord# | widens with the highest bit as a sign | 4294967295 | 18446744073709551615 | 4294967295
b_r14 :: Word32 -> Word
b_r14 !x = fromIntegral (fromIntegral x :: Int32)

-- @ a_r15 | narrow8Int# | only masks, so the 8 bits are read without a sign | 200 | 200 | -56
a_r15 :: Int -> Int
a_r15 !x = x .&. 0xFF

-- @ b_r15 | narrow8Int# | the limit is off by one, 128 stays positive | 128 | 128 | -128
b_r15 :: Int -> Int
b_r15 !x =
  let !m = x .&. 0xFF
  in if m > 0x80 then m - 0x100 else m

-- @ a_r16 | narrow16Int# | only masks, so the 16 bits are read without a sign | 40000 | 40000 | -25536
a_r16 :: Int -> Int
a_r16 !x = x .&. 0xFFFF

-- @ b_r16 | narrow16Word# | reads the 16 bits with a sign, as for Int | 40000 | 18446744073709526080 | 40000
b_r16 :: Word -> Word
b_r16 !x = fromIntegral (fromIntegral x :: Int16)

-- @ a_r17 | narrow32Int# | only masks, so the 32 bits are read without a sign | 3000000000 | 3000000000 | -1294967296
a_r17 :: Int -> Int
a_r17 !x = x .&. 0xFFFFFFFF

-- @ b_r17 | narrow32Word# | reads the 32 bits with a sign, as for Int | 4294967295 | 18446744073709551615 | 4294967295
b_r17 :: Word -> Word
b_r17 !x = fromIntegral (fromIntegral x :: Int32)

-- @ a_r18 | addIntC# | the second part is the carry of the sum without signs | (-1) 1 | (0, 1) | (0, 0)
a_r18 :: Int -> Int -> (Int, Int)
a_r18 !x !y =
  let !s = x + y
      !c = if (fromIntegral s :: Word) < fromIntegral x then 1 else 0
  in (s, c)

-- @ b_r18 | addIntC# | sees only a sum above the range, not one below it | (-9223372036854775808) (-1) | (9223372036854775807, 0) | (9223372036854775807, 1)
b_r18 :: Int -> Int -> (Int, Int)
b_r18 !x !y =
  let !s = x + y
      !c = if x > 0 && y > 0 && s < 0 then 1 else 0
  in (s, c)

-- @ a_r19 | subIntC# | keeps the test of addIntC#, that x and y have the same sign | 1 2 | (-1, 1) | (-1, 0)
a_r19 :: Int -> Int -> (Int, Int)
a_r19 !x !y =
  let !s = x - y
      !c = if (x < 0) == (y < 0) && (s < 0) /= (x < 0) then 1 else 0
  in (s, c)

-- @ b_r19 | subIntC# | is addIntC# of x and -y, wrong for the least y | 0 (-9223372036854775808) | (-9223372036854775808, 0) | (-9223372036854775808, 1)
b_r19 :: Int -> Int -> (Int, Int)
b_r19 !x !y =
  let !z = negate y
      !s = x + z
      !c = if (x < 0) == (z < 0) && (s < 0) /= (x < 0) then 1 else 0
  in (s, c)

-- @ a_r20 | addWordC# | tests sum <= x and not sum < x | 7 0 | (7, 1) | (7, 0)
a_r20 :: Word -> Word -> (Word, Int)
a_r20 !x !y =
  let !s = x + y
      !c = if s <= x then 1 else 0
  in (s, c)

-- @ b_r20 | addWordC# | the second part tells of the range of Int, as in addIntC# | 9223372036854775807 1 | (9223372036854775808, 1) | (9223372036854775808, 0)
b_r20 :: Word -> Word -> (Word, Int)
b_r20 !x !y =
  let !s = x + y
      !i = fromIntegral x :: Int
      !j = fromIntegral y :: Int
      !k = fromIntegral s :: Int
      !c = if (i < 0) == (j < 0) && (k < 0) /= (i < 0) then 1 else 0
  in (s, c)

-- @ a_r21 | subWordC# | the second part is 1 also for equal numbers | 5 5 | (0, 1) | (0, 0)
a_r21 :: Word -> Word -> (Word, Int)
a_r21 !x !y =
  let !s = x - y
      !c = if x <= y then 1 else 0
  in (s, c)

-- @ b_r21 | subWordC# | compares as numbers with a sign | 9223372036854775808 1 | (9223372036854775807, 1) | (9223372036854775807, 0)
b_r21 :: Word -> Word -> (Word, Int)
b_r21 !x !y =
  let !s = x - y
      !c = if (fromIntegral x :: Int) < fromIntegral y then 1 else 0
  in (s, c)

-- @ a_r22 | plusWord2# | the low word comes first, as in addWordC# | 1 2 | (3, 0) | (0, 3)
a_r22 :: Word -> Word -> (Word, Word)
a_r22 !x !y =
  let !s = x + y
      !h = if s < x then 1 else 0
  in (s, h)

-- @ b_r22 | plusWord2# | adds as numbers with a sign, so the high word is wrong | 18446744073709551615 1 | (0, 0) | (1, 0)
b_r22 :: Word -> Word -> (Word, Word)
b_r22 !x !y =
  let !s = toInteger (fromIntegral x :: Int) + toInteger (fromIntegral y :: Int)
      !h = fromInteger (s `unsafeShiftR` 64)
      !l = fromInteger s
  in (h, l)

-- @ a_r23 | timesWord2# | the low word comes first | 2 3 | (6, 0) | (0, 6)
a_r23 :: Word -> Word -> (Word, Word)
a_r23 !x !y =
  let !p = toInteger x * toInteger y
      !h = fromInteger (p `unsafeShiftR` 64)
      !l = fromInteger p
  in (l, h)

-- @ b_r23 | timesWord2# | multiplies as numbers with a sign, so the high word is wrong | 18446744073709551615 2 | (18446744073709551615, 18446744073709551614) | (1, 18446744073709551614)
b_r23 :: Word -> Word -> (Word, Word)
b_r23 !x !y =
  let !p = toInteger (fromIntegral x :: Int) * toInteger (fromIntegral y :: Int)
      !h = fromInteger (p `unsafeShiftR` 64)
      !l = fromInteger p
  in (h, l)

-- @ a_r24 | andWord32# | cut to 16 bits, copied from the line for Word16 | 65536 65536 | 0 | 65536
a_r24 :: Word32 -> Word32 -> Word32
a_r24 !x !y = fromIntegral (fromIntegral (x .&. y) :: Word16)

-- @ b_r24 | andI# | is the logical and of two truth values, not bit by bit | 6 3 | 1 | 2
b_r24 :: Int -> Int -> Int
b_r24 !x !y = if x /= 0 && y /= 0 then 1 else 0

-- @ a_r25 | orWord32# | cut to 16 bits, copied from the line for Word16 | 65536 1 | 1 | 65537
a_r25 :: Word32 -> Word32 -> Word32
a_r25 !x !y = fromIntegral (fromIntegral (x .|. y) :: Word16)

-- @ b_r25 | or# | is xor, which differs only where both have a 1 | 3 1 | 2 | 3
b_r25 :: Word -> Word -> Word
b_r25 !x !y = x `xor` y

-- @ a_r26 | xorWord32# | cut to 16 bits, copied from the line for Word16 | 65536 1 | 1 | 65537
a_r26 :: Word32 -> Word32 -> Word32
a_r26 !x !y = fromIntegral (fromIntegral (x `xor` y) :: Word16)

-- @ b_r26 | xor# | is or, which differs only where both have a 1 | 3 1 | 3 | 2
b_r26 :: Word -> Word -> Word
b_r26 !x !y = x .|. y

-- @ a_r27 | notWord16# | flips only the lowest 8 bits, the mask is that of Word8 | 0 | 255 | 65535
a_r27 :: Word16 -> Word16
a_r27 !x = x `xor` 0xFF

-- @ b_r27 | notWord32# | the argument is cut to 16 bits before it is flipped | 65536 | 4294967295 | 4294901759
b_r27 :: Word32 -> Word32
b_r27 !x = complement (x .&. 0xFFFF)

-- @ a_r28 | uncheckedShiftLWord16# | cut to 8 bits, copied from the line for Word8 | 1 8 | 0 | 256
a_r28 :: Word16 -> Int -> Word16
a_r28 !x !i = fromIntegral (fromIntegral (x `unsafeShiftL` i) :: Word8)

-- @ b_r28 | uncheckedShiftL# | takes the shift modulo 32 and not 64 | 1 40 | 256 | 1099511627776
b_r28 :: Word -> Int -> Word
b_r28 !x !i = x `unsafeShiftL` (i .&. 31)

-- @ a_r29 | uncheckedIShiftRL# | copies of the sign come in, not zeros | (-8) 1 | -4 | 9223372036854775804
a_r29 :: Int -> Int -> Int
a_r29 !x !i = x `unsafeShiftR` i

-- @ b_r29 | uncheckedShiftRLInt8# | widened with its sign before the shift, so ones come in | (-128) 1 | -64 | 64
b_r29 :: Int8 -> Int -> Int8
b_r29 !x !i = fromIntegral ((fromIntegral x :: Word) `unsafeShiftR` i)

-- @ a_r30 | uncheckedIShiftRA# | zeros come in, not copies of the sign | (-8) 1 | 9223372036854775804 | -4
a_r30 :: Int -> Int -> Int
a_r30 !x !i = fromIntegral ((fromIntegral x :: Word) `unsafeShiftR` i)

-- @ b_r30 | uncheckedIShiftRA# | divides by the power of 2 with quot, rounding towards 0 | (-7) 1 | -3 | -4
b_r30 :: Int -> Int -> Int
b_r30 !x !i = x `quot` (1 `unsafeShiftL` i)

-- @ a_r31 | popCnt8# | counts in all 64 bits, those above are not ignored | 256 | 1 | 0
a_r31 :: Word -> Word
a_r31 !x = fromIntegral (popCount x)

-- @ b_r31 | popCnt32# | counts only in the lowest 16 bits, the mask is that of popCnt16# | 65536 | 0 | 1
b_r31 :: Word -> Word
b_r31 !x = fromIntegral (popCount (x .&. 0xFFFF))

-- @ a_r32 | clz8# | counts from bit 63 and not from bit 7 | 1 | 63 | 7
a_r32 :: Word -> Word
a_r32 !x = fromIntegral (countLeadingZeros (x .&. 0xFF))

-- @ b_r32 | clz8# | takes 56 from the count in 64 bits, those above not cleared | 256 | 18446744073709551615 | 8
b_r32 :: Word -> Word
b_r32 !x = fromIntegral (countLeadingZeros x - 56)

-- @ a_r33 | ctz8# | gives 64 and not 8 when the lowest 8 bits are 0 | 0 | 64 | 8
a_r33 :: Word -> Word
a_r33 !x = fromIntegral (countTrailingZeros (x .&. 0xFF))

-- @ b_r33 | ctz8# | only 0 itself gives 8, the bits above are not ignored | 512 | 9 | 8
b_r33 :: Word -> Word
b_r33 !x
  | x == 0 = 8
  | otherwise = fromIntegral (countTrailingZeros x)

-- @ a_r34 | seq | does not evaluate the first argument | undefined 1 | 1 | throws
a_r34 :: a -> b -> b
a_r34 _ y = y

-- @ b_r34 | seq | evaluates the second argument first | undefined endless | runs for ever | throws
b_r34 :: a -> b -> b
b_r34 x !y = x `seq` y

-- @ a_r35 | none | a function of type a -> a that gives a value can only be the identity
-- @ b_r35 | none | evaluating x earlier cannot be seen, the result being x itself
