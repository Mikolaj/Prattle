{-# LANGUAGE GHC2024 #-}
module Near where
import Prelude hiding (undefined)
import Lift

-- @ a_naturalAdd | naturalAdd | the sum of two small numbers goes round at 64 bits | (2 ^ 64 - 1) 1 | 0 | 18446744073709551616
a_naturalAdd :: Natural -> Natural -> Natural
a_naturalAdd !x !y
  | x < 2 ^ 64 && y < 2 ^ 64 =
      fromIntegral (fromIntegral x + fromIntegral y :: Word)
  | otherwise = x + y

-- @ b_naturalAdd | naturalAdd | evaluates the second argument first | endless undefined | throws | runs for ever
b_naturalAdd :: Natural -> Natural -> Natural
b_naturalAdd x !y = x + y

-- @ a_naturalSubThrow | naturalSubThrow | throws also when the two are equal | 3 3 | throws | 0
a_naturalSubThrow :: Natural -> Natural -> Natural
a_naturalSubThrow !x !y
  | x <= y = throw Underflow
  | otherwise = x - y

-- @ b_naturalSubThrow | naturalSubThrow | evaluates the second argument first | endless undefined | throws | runs for ever
b_naturalSubThrow :: Natural -> Natural -> Natural
b_naturalSubThrow x !y
  | x < y = throw Underflow
  | otherwise = x - y

-- @ a_naturalMul | naturalMul | evaluates the second argument also when the first is 0 | 0 undefined | throws | 0
a_naturalMul :: Natural -> Natural -> Natural
a_naturalMul !x !y = x * y

-- @ b_naturalMul | naturalMul | the short way for 0 looks at the second argument, not the first | undefined 0 | 0 | throws
b_naturalMul :: Natural -> Natural -> Natural
b_naturalMul x !y
  | y == 0 = 0
  | otherwise = x * y

-- @ a_naturalEq | naturalEq | evaluates the second argument first | endless undefined | throws | runs for ever
a_naturalEq :: Natural -> Natural -> Bool
a_naturalEq x !y = x == y

-- @ b_naturalEq | naturalEq | compares only the lowest 64 bits | 0 (2 ^ 64) | True | False
b_naturalEq :: Natural -> Natural -> Bool
b_naturalEq !x !y = (fromIntegral x :: Word) == fromIntegral y

-- @ a_naturalNe | naturalNe | copied from naturalEq and not negated | 3 3 | True | False
a_naturalNe :: Natural -> Natural -> Bool
a_naturalNe !x !y = x == y

-- @ b_naturalNe | naturalNe | evaluates the second argument first | endless undefined | throws | runs for ever
b_naturalNe :: Natural -> Natural -> Bool
b_naturalNe x !y = x /= y

-- @ a_naturalNegate | naturalNegate | stops at 0 for a positive number and does not throw | 5 | 0 | throws
a_naturalNegate :: Natural -> Natural
a_naturalNegate !_ = 0

-- @ b_naturalNegate | naturalNegate | throws always, the case of 0 is forgotten | 0 | throws | 0
b_naturalNegate :: Natural -> Natural
b_naturalNegate !_ = throw Underflow

-- @ a_naturalSignum | naturalSignum | gives 1 always, the case of 0 is forgotten | 0 | 1 | 0
a_naturalSignum :: Natural -> Natural
a_naturalSignum !_ = 1

-- @ b_naturalSignum | naturalSignum | looks only at the lowest 64 bits | (2 ^ 64) | 0 | 1
b_naturalSignum :: Natural -> Natural
b_naturalSignum !x = fromIntegral (signum (fromIntegral x :: Word))

-- @ a_integerToNaturalThrow | integerToNaturalThrow | gives the absolute value of a negative number, as integerToNatural does | (-5) | 5 | throws
a_integerToNaturalThrow :: Integer -> Natural
a_integerToNaturalThrow !i = fromInteger (abs i)

-- @ b_integerToNaturalThrow | integerToNaturalThrow | throws also at 0 | 0 | throws | 0
b_integerToNaturalThrow :: Integer -> Natural
b_integerToNaturalThrow !i
  | i <= 0 = throw Underflow
  | otherwise = fromInteger i

-- @ a_naturalQuot | naturalQuot | evaluates the divisor first, to compare it with 0 | endless undefined | throws | runs for ever
a_naturalQuot :: Natural -> Natural -> Natural
a_naturalQuot n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `quot` d

-- @ b_naturalQuot | naturalQuot | does not evaluate the divisor when the dividend is 0 | 0 undefined | 0 | throws
b_naturalQuot :: Natural -> Natural -> Natural
b_naturalQuot !n d
  | n == 0 = 0
  | otherwise = d `seq` (n `quot` d)

-- @ a_naturalRem | naturalRem | evaluates the divisor first, to compare it with 0 | endless undefined | throws | runs for ever
a_naturalRem :: Natural -> Natural -> Natural
a_naturalRem n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `rem` d

-- @ b_naturalRem | naturalRem | with a small dividend a big divisor is cut to 64 bits | 5 (2 ^ 64 + 2) | 1 | 5
b_naturalRem :: Natural -> Natural -> Natural
b_naturalRem !n !d
  | n < 2 ^ 64 = fromIntegral (fromIntegral n `rem` fromIntegral d :: Word)
  | otherwise = n `rem` d

-- @ a_naturalLt | naturalLt | True also when the two are equal | 3 3 | True | False
a_naturalLt :: Natural -> Natural -> Bool
a_naturalLt !x !y = x <= y

-- @ b_naturalLt | naturalLt | written as naturalGt y x, so the second argument is evaluated first | endless undefined | throws | runs for ever
b_naturalLt :: Natural -> Natural -> Bool
b_naturalLt x !y = y > x

-- @ a_naturalGt | naturalGt | written as naturalLt y x, so the second argument is evaluated first | endless undefined | throws | runs for ever
a_naturalGt :: Natural -> Natural -> Bool
a_naturalGt x !y = y < x

-- @ b_naturalGt | naturalGt | written as not less, so True when the two are equal | 3 3 | True | False
b_naturalGt :: Natural -> Natural -> Bool
b_naturalGt !x !y = not (x < y)

-- @ a_integerFromNatural | integerFromNatural | a small number goes through Int, so 2^63 and more become negative | (2 ^ 63) | -9223372036854775808 | 9223372036854775808
a_integerFromNatural :: Natural -> Integer
a_integerFromNatural !n
  | n < 2 ^ 64 = toInteger (fromIntegral n :: Int)
  | otherwise = toInteger n

-- @ b_integerFromNatural | integerFromNatural | goes through Word, so a big number is cut to 64 bits | (2 ^ 64) | 0 | 18446744073709551616
b_integerFromNatural :: Natural -> Integer
b_integerFromNatural !n = toInteger (fromIntegral n :: Word)

-- @ a_integerToWordH | integerToWord# | takes the bits of the absolute value of a negative number | (-1) | 1 | 18446744073709551615
a_integerToWordH :: Integer -> Word
a_integerToWordH !i = fromInteger (abs i)

-- @ b_integerToWordH | integerToWord# | a big negative number gives the low word of its magnitude, not negated | (-(2 ^ 64) - 1) | 1 | 18446744073709551615
b_integerToWordH :: Integer -> Word
b_integerToWordH !i
  | i < -(2 ^ 63) = fromInteger (abs i)
  | otherwise = fromInteger i

-- @ a_integerToInt | integerToInt# | stops at the ends of the range of Int instead of going round | (2 ^ 63) | 9223372036854775807 | -9223372036854775808
a_integerToInt :: Integer -> Int
a_integerToInt !i = fromInteger (max (-(2 ^ 63)) (min (2 ^ 63 - 1) i))

-- @ b_integerToInt | integerToInt# | a big negative number gives the low word of its magnitude, not negated | (-(2 ^ 64) - 1) | 1 | -1
b_integerToInt :: Integer -> Int
b_integerToInt !i
  | i < -(2 ^ 63) = fromInteger (abs i)
  | otherwise = fromInteger i

-- @ a_integerEq | integerEq | evaluates the second argument first | endless undefined | throws | runs for ever
a_integerEq :: Integer -> Integer -> Bool
a_integerEq x !y = x == y

-- @ b_integerEq | integerEq | two big numbers are compared by magnitude, the sign is forgotten | (2 ^ 64) (-(2 ^ 64)) | True | False
b_integerEq :: Integer -> Integer -> Bool
b_integerEq !x !y
  | abs x >= 2 ^ 64 && abs y >= 2 ^ 64 = abs x == abs y
  | otherwise = x == y

-- @ a_integerNe | integerNe | copied from integerEq and not negated | 3 3 | True | False
a_integerNe :: Integer -> Integer -> Bool
a_integerNe !x !y = x == y

-- @ b_integerNe | integerNe | compares only the lowest 64 bits | 0 (2 ^ 64) | False | True
b_integerNe :: Integer -> Integer -> Bool
b_integerNe !x !y = (fromInteger x :: Int) /= fromInteger y

-- @ a_integerLt | integerLt | True also when the two are equal | 3 3 | True | False
a_integerLt :: Integer -> Integer -> Bool
a_integerLt !x !y = x <= y

-- @ b_integerLt | integerLt | two big negative numbers are compared by magnitude, not the other way round | (-(2 ^ 65)) (-(2 ^ 64)) | False | True
b_integerLt :: Integer -> Integer -> Bool
b_integerLt !x !y
  | x < -(2 ^ 63) && y < -(2 ^ 63) = abs x < abs y
  | otherwise = x < y

-- @ a_integerGt | integerGt | written as integerLt y x, so the second argument is evaluated first | endless undefined | throws | runs for ever
a_integerGt :: Integer -> Integer -> Bool
a_integerGt x !y = y < x

-- @ b_integerGt | integerGt | written as not less, so True when the two are equal | 3 3 | True | False
b_integerGt :: Integer -> Integer -> Bool
b_integerGt !x !y = not (x < y)

-- @ a_integerLe | integerLe | False when the two are equal | 3 3 | False | True
a_integerLe :: Integer -> Integer -> Bool
a_integerLe !x !y = x < y

-- @ b_integerLe | integerLe | written as not (y < x), so the second argument is evaluated first | endless undefined | throws | runs for ever
b_integerLe :: Integer -> Integer -> Bool
b_integerLe x !y = not (y < x)

-- @ a_integerGe | integerGe | written as integerLe y x, so the second argument is evaluated first | endless undefined | throws | runs for ever
a_integerGe :: Integer -> Integer -> Bool
a_integerGe x !y = y <= x

-- @ b_integerGe | integerGe | two big negative numbers are compared by magnitude, not the other way round | (-(2 ^ 64)) (-(2 ^ 65)) | False | True
b_integerGe :: Integer -> Integer -> Bool
b_integerGe !x !y
  | x < -(2 ^ 63) && y < -(2 ^ 63) = abs x >= abs y
  | otherwise = x >= y

-- @ a_integerAdd | integerAdd | the sum of two small numbers goes round at the range of Int | (2 ^ 63 - 1) 1 | -9223372036854775808 | 9223372036854775808
a_integerAdd :: Integer -> Integer -> Integer
a_integerAdd !x !y
  | fits x && fits y = toInteger (fromInteger x + fromInteger y :: Int)
  | otherwise = x + y
  where
    fits i = i == toInteger (fromInteger i :: Int)

-- @ b_integerAdd | integerAdd | evaluates the second argument first | endless undefined | throws | runs for ever
b_integerAdd :: Integer -> Integer -> Integer
b_integerAdd x !y = x + y

-- @ a_integerSub | integerSub | the difference of two small numbers goes round at the range of Int | (-(2 ^ 63)) 1 | 9223372036854775807 | -9223372036854775809
a_integerSub :: Integer -> Integer -> Integer
a_integerSub !x !y
  | fits x && fits y = toInteger (fromInteger x - fromInteger y :: Int)
  | otherwise = x - y
  where
    fits i = i == toInteger (fromInteger i :: Int)

-- @ b_integerSub | integerSub | negates the second argument first, then adds, so evaluates the second first | endless undefined | throws | runs for ever
b_integerSub :: Integer -> Integer -> Integer
b_integerSub x !y = x - y

-- @ a_integerMul | integerMul | does not evaluate the second argument when the first is 0, like naturalMul | 0 undefined | 0 | throws
a_integerMul :: Integer -> Integer -> Integer
a_integerMul !x y
  | x == 0 = 0
  | otherwise = y `seq` (x * y)

-- @ b_integerMul | integerMul | does not evaluate the first argument when the second is 0 | undefined 0 | 0 | throws
b_integerMul :: Integer -> Integer -> Integer
b_integerMul x !y
  | y == 0 = 0
  | otherwise = x * y

-- @ a_integerQuot | integerQuot | tests the divisor for 0 before the dividend is evaluated | endless 0 | throws | runs for ever
a_integerQuot :: Integer -> Integer -> Integer
a_integerQuot n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `quot` d

-- @ b_integerQuot | integerQuot | the least Int divided by -1 goes round | (-(2 ^ 63)) (-1) | -9223372036854775808 | 9223372036854775808
b_integerQuot :: Integer -> Integer -> Integer
b_integerQuot !n !d
  | d == 0 = throw DivideByZero
  | d == -1 && n == -(2 ^ 63) = n
  | otherwise = n `quot` d

-- @ a_integerRem | integerRem | the remainder has the sign of the divisor, as in mod | (-7) 2 | 1 | -1
a_integerRem :: Integer -> Integer -> Integer
a_integerRem !n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `mod` d

-- @ b_integerRem | integerRem | tests the divisor for 0 before the dividend is evaluated | endless 0 | throws | runs for ever
b_integerRem :: Integer -> Integer -> Integer
b_integerRem n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `rem` d

-- @ a_integerDiv | integerDiv | rounds towards 0 and not down | (-7) 2 | -3 | -4
a_integerDiv :: Integer -> Integer -> Integer
a_integerDiv !n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `quot` d

-- @ b_integerDiv | integerDiv | with different signs subtracts 1 also when the division is exact | (-6) 2 | -4 | -3
b_integerDiv :: Integer -> Integer -> Integer
b_integerDiv !n !d
  | d == 0 = throw DivideByZero
  | signum n * signum d < 0 = n `quot` d - 1
  | otherwise = n `quot` d

-- @ a_integerMod | integerMod | the remainder has the sign of the dividend, as in rem | (-7) 2 | -1 | 1
a_integerMod :: Integer -> Integer -> Integer
a_integerMod !n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `rem` d

-- @ b_integerMod | integerMod | with different signs adds the divisor also when the remainder is 0 | (-6) 2 | 2 | 0
b_integerMod :: Integer -> Integer -> Integer
b_integerMod !n !d
  | d == 0 = throw DivideByZero
  | signum n * signum d < 0 = n `rem` d + d
  | otherwise = n `rem` d

-- @ a_integerQuotRem | integerQuotRem | the pair is there before the arguments are evaluated | undefined 1 | (throws, throws) | throws
a_integerQuotRem :: Integer -> Integer -> (Integer, Integer)
a_integerQuotRem n d = (n `quot` d, n `rem` d)

-- @ b_integerQuotRem | integerQuotRem | division by 0 throws only in the parts, the pair is there | 1 0 | (throws, throws) | throws
b_integerQuotRem :: Integer -> Integer -> (Integer, Integer)
b_integerQuotRem !n !d = (n `quot` d, n `rem` d)

-- @ a_integerDivMod | integerDivMod | division by 0 throws only in the parts, the pair is there | 1 0 | (throws, throws) | throws
a_integerDivMod :: Integer -> Integer -> (Integer, Integer)
a_integerDivMod !n !d = (n `div` d, n `mod` d)

-- @ b_integerDivMod | integerDivMod | with different signs corrects both parts also when the division is exact | (-6) 2 | (-4, 2) | (-3, 0)
b_integerDivMod :: Integer -> Integer -> (Integer, Integer)
b_integerDivMod !n !d =
  case n `quotRem` d of
    (!q, !r)
      | signum n * signum d < 0 -> (q - 1, r + d)
      | otherwise -> (q, r)

-- @ a_integerCompare | integerCompare | evaluates the second argument first | endless undefined | throws | runs for ever
a_integerCompare :: Integer -> Integer -> Ordering
a_integerCompare x !y = compare x y

-- @ b_integerCompare | integerCompare | two big negative numbers are compared by magnitude, not the other way round | (-(2 ^ 65)) (-(2 ^ 64)) | GT | LT
b_integerCompare :: Integer -> Integer -> Ordering
b_integerCompare !x !y
  | x < -(2 ^ 63) && y < -(2 ^ 63) = compare (abs x) (abs y)
  | otherwise = compare x y

-- @ a_integerNegate | integerNegate | the least Int is negated as an Int and stays negative | (-(2 ^ 63)) | -9223372036854775808 | 9223372036854775808
a_integerNegate :: Integer -> Integer
a_integerNegate !x
  | x == toInteger (fromInteger x :: Int) =
      toInteger (negate (fromInteger x :: Int))
  | otherwise = negate x

-- @ b_integerNegate | integerNegate | goes through Int, so a big number is cut to 64 bits | (2 ^ 64) | 0 | -18446744073709551616
b_integerNegate :: Integer -> Integer
b_integerNegate !x = toInteger (negate (fromInteger x :: Int))

-- @ a_integerAbs | integerAbs | the least Int is negated as an Int and stays negative | (-(2 ^ 63)) | -9223372036854775808 | 9223372036854775808
a_integerAbs :: Integer -> Integer
a_integerAbs !x
  | x == toInteger (fromInteger x :: Int) = toInteger (abs (fromInteger x :: Int))
  | otherwise = abs x

-- @ b_integerAbs | integerAbs | a big negative number is given back unchanged | (-(2 ^ 64)) | -18446744073709551616 | 18446744073709551616
b_integerAbs :: Integer -> Integer
b_integerAbs !x
  | x < 0 && x >= -(2 ^ 63) = negate x
  | otherwise = x

-- @ a_integerSignum | integerSignum | gives 1 for 0, only negative numbers are told apart | 0 | 1 | 0
a_integerSignum :: Integer -> Integer
a_integerSignum !x
  | x < 0 = -1
  | otherwise = 1

-- @ b_integerSignum | integerSignum | takes the sign of the lowest 64 bits as an Int | (2 ^ 63) | -1 | 1
b_integerSignum :: Integer -> Integer
b_integerSignum !x = toInteger (signum (fromInteger x :: Int))

-- @ a_naturalLe | naturalLe | False when the two are equal | 3 3 | False | True
a_naturalLe :: Natural -> Natural -> Bool
a_naturalLe !x !y = x < y

-- @ b_naturalLe | naturalLe | written as not (y < x), so the second argument is evaluated first | endless undefined | throws | runs for ever
b_naturalLe :: Natural -> Natural -> Bool
b_naturalLe x !y = not (y < x)

-- @ a_naturalGe | naturalGe | written as naturalLe y x, so the second argument is evaluated first | endless undefined | throws | runs for ever
a_naturalGe :: Natural -> Natural -> Bool
a_naturalGe x !y = y <= x

-- @ b_naturalGe | naturalGe | False when the two are equal | 3 3 | False | True
b_naturalGe :: Natural -> Natural -> Bool
b_naturalGe !x !y = x > y

-- @ a_naturalCompare | naturalCompare | evaluates the second argument first | endless undefined | throws | runs for ever
a_naturalCompare :: Natural -> Natural -> Ordering
a_naturalCompare x !y = compare x y

-- @ b_naturalCompare | naturalCompare | compares only the lowest 64 bits | (2 ^ 64) 1 | LT | GT
b_naturalCompare :: Natural -> Natural -> Ordering
b_naturalCompare !x !y = compare (fromIntegral x :: Word) (fromIntegral y)

-- @ a_naturalQuotRem | naturalQuotRem | the pair is there before the arguments are evaluated | undefined 1 | (throws, throws) | throws
a_naturalQuotRem :: Natural -> Natural -> (Natural, Natural)
a_naturalQuotRem n d = (n `quot` d, n `rem` d)

-- @ b_naturalQuotRem | naturalQuotRem | evaluates the divisor first, to compare it with 0 | endless undefined | throws | runs for ever
b_naturalQuotRem :: Natural -> Natural -> (Natural, Natural)
b_naturalQuotRem n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `seq` (n `quot` d, n `rem` d)

-- @ a_divInt | divInt# | rounds towards 0 and not down | (-7) 2 | -3 | -4
a_divInt :: Int -> Int -> Int
a_divInt !x !y = x `quot` y

-- @ b_divInt | divInt# | with different signs subtracts 1 also when the division is exact | (-6) 2 | -4 | -3
b_divInt :: Int -> Int -> Int
b_divInt !x !y
  | signum x * signum y < 0 = x `quot` y - 1
  | otherwise = x `quot` y

-- @ a_modInt | modInt# | the remainder has the sign of the dividend, as in rem | (-7) 2 | -1 | 1
a_modInt :: Int -> Int -> Int
a_modInt !x !y = x `rem` y

-- @ b_modInt | modInt# | the remainder is never negative, also for a negative divisor | 7 (-2) | 1 | -1
b_modInt :: Int -> Int -> Int
b_modInt !x !y = x `mod` abs y

-- @ a_noinline | none | the result is the argument, so evaluating it early or late gives the same
-- @ b_noinline | none | at the type a -> a nothing but throwing or running for ever could differ

-- @ a_divModInt | divModInt# | gives quot and rem, not corrected for different signs | (-7) 2 | (-3, -1) | (-4, 1)
a_divModInt :: Int -> Int -> (Int, Int)
a_divModInt !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in (q, r)

-- @ b_divModInt | divModInt# | with different signs corrects both parts also when the division is exact | (-6) 2 | (-4, 2) | (-3, 0)
b_divModInt :: Int -> Int -> (Int, Int)
b_divModInt !x !y
  | signum x * signum y < 0 = (q - 1, r + y)
  | otherwise = (q, r)
  where
    !q = x `quot` y
    !r = x `rem` y

-- @ a_integerFromWord | integerFromWord# | goes through Int, so 2^63 and more become negative | maxBound | -1 | 18446744073709551615
a_integerFromWord :: Word -> Integer
a_integerFromWord !w = toInteger (fromIntegral w :: Int)

-- @ b_integerFromWord | integerFromWord# | the limit is wrong by one, exactly 2^63 is still taken as an Int | (2 ^ 63) | -9223372036854775808 | 9223372036854775808
b_integerFromWord :: Word -> Integer
b_integerFromWord !w
  | w <= 2 ^ 63 = toInteger (fromIntegral w :: Int)
  | otherwise = toInteger w

-- @ a_integerQuotRemH | integerQuotRem# | division by 0 throws only in the parts, the pair is there | 1 0 | (throws, throws) | throws
a_integerQuotRemH :: Integer -> Integer -> (Integer, Integer)
a_integerQuotRemH !n !d = (n `quot` d, n `rem` d)

-- @ b_integerQuotRemH | integerQuotRem# | the least Int divided by -1 goes round | (-(2 ^ 63)) (-1) | (-9223372036854775808, 0) | (9223372036854775808, 0)
b_integerQuotRemH :: Integer -> Integer -> (Integer, Integer)
b_integerQuotRemH !n !d
  | d == 0 = throw DivideByZero
  | d == -1 && n == -(2 ^ 63) = (n, 0)
  | otherwise = (n `quot` d, n `rem` d)

-- @ a_integerToWord | integerToWord | takes the bits of the absolute value of a negative number | (-1) | 1 | 18446744073709551615
a_integerToWord :: Integer -> Word
a_integerToWord !i = fromInteger (abs i)

-- @ b_integerToWord | integerToWord | a big negative number gives the low word of its magnitude, not negated | (-(2 ^ 64) - 1) | 1 | 18446744073709551615
b_integerToWord :: Integer -> Word
b_integerToWord !i
  | i < -(2 ^ 63) = fromInteger (abs i)
  | otherwise = fromInteger i

-- @ a_unpackCString | unpackCString# | decodes UTF-8, as unpackCStringUtf8# does | [195,169,0] | "\233" | "\195\169"
a_unpackCString :: [Word8] -> [Char]
a_unpackCString = go . map fromIntegral . takeWhile (/= 0)
  where
    go :: [Int] -> [Char]
    go (b : c : bs)
      | b >= 0xC0 && b < 0xE0 =
          chr ((b .&. 0x1F) * 64 + (c .&. 0x3F)) : go bs
    go (b : c : d : bs)
      | b >= 0xE0 && b < 0xF0 =
          chr ((b .&. 0x0F) * 4096 + (c .&. 0x3F) * 64 + (d .&. 0x3F)) : go bs
    go (b : c : d : e : bs)
      | b >= 0xF0 =
          chr ((b .&. 0x07) * 262144 + (c .&. 0x3F) * 4096
               + (d .&. 0x3F) * 64 + (e .&. 0x3F)) : go bs
    go (b : bs) = chr b : go bs
    go [] = []

-- @ b_unpackCString | unpackCString# | drops the last byte and does not stop at an earlier 0 | [97,0,98,0] | "a\NULb" | "a"
b_unpackCString :: [Word8] -> [Char]
b_unpackCString [] = []
b_unpackCString [_] = []
b_unpackCString (b : bs) =
  let !c = chr (fromIntegral b)
  in c : b_unpackCString bs

-- @ a_shiftL | shiftL# | the count is taken modulo 64, as the machine does | 1 65 | 2 | 0
a_shiftL :: Word -> Int -> Word
a_shiftL !a !b = a `unsafeShiftL` (b .&. 63)

-- @ b_shiftL | shiftL# | the limit is wrong by one, a shift by exactly 64 reaches the machine | 1 64 | 1 | 0
b_shiftL :: Word -> Int -> Word
b_shiftL !a !b
  | b > 64 = 0
  | otherwise = a `unsafeShiftL` (b .&. 63)

-- @ a_shiftRL | shiftRL# | the count is taken modulo 64, as the machine does | 8 65 | 4 | 0
a_shiftRL :: Word -> Int -> Word
a_shiftRL !a !b = a `unsafeShiftR` (b .&. 63)

-- @ b_shiftRL | shiftRL# | shifts as an Int, copies of the highest bit come in | (2 ^ 63) 1 | 13835058055282163712 | 4611686018427387904
b_shiftRL :: Word -> Int -> Word
b_shiftRL !a !b
  | b >= 64 = 0
  | otherwise = fromIntegral ((fromIntegral a :: Int) `unsafeShiftR` b)

-- @ a_iShiftL | iShiftL# | the count is taken modulo 64, as the machine does | 1 65 | 2 | 0
a_iShiftL :: Int -> Int -> Int
a_iShiftL !a !b = a `unsafeShiftL` (b .&. 63)

-- @ b_iShiftL | iShiftL# | the limit is wrong by one, a shift by 63 gives 0 already | 1 63 | 0 | -9223372036854775808
b_iShiftL :: Int -> Int -> Int
b_iShiftL !a !b
  | b >= 63 = 0
  | otherwise = a `unsafeShiftL` b

-- @ a_shiftLWord64 | shiftLWord64# | the count is taken modulo 64, as the machine does | 1 65 | 2 | 0
a_shiftLWord64 :: Word64 -> Int -> Word64
a_shiftLWord64 !a !b = a `unsafeShiftL` (b .&. 63)

-- @ b_shiftLWord64 | shiftLWord64# | the limit is wrong by one, a shift by exactly 64 reaches the machine | 1 64 | 1 | 0
b_shiftLWord64 :: Word64 -> Int -> Word64
b_shiftLWord64 !a !b
  | b > 64 = 0
  | otherwise = a `unsafeShiftL` (b .&. 63)

-- @ a_shiftRLWord64 | shiftRLWord64# | the count is taken modulo 64, as the machine does | 8 65 | 4 | 0
a_shiftRLWord64 :: Word64 -> Int -> Word64
a_shiftRLWord64 !a !b = a `unsafeShiftR` (b .&. 63)

-- @ b_shiftRLWord64 | shiftRLWord64# | shifts as an Int64, copies of the highest bit come in | (2 ^ 63) 1 | 13835058055282163712 | 4611686018427387904
b_shiftRLWord64 :: Word64 -> Int -> Word64
b_shiftRLWord64 !a !b
  | b >= 64 = 0
  | otherwise = fromIntegral ((fromIntegral a :: Int64) `unsafeShiftR` b)

-- @ a_integerToWord64 | integerToWord64# | takes the bits of the absolute value of a negative number | (-1) | 1 | 18446744073709551615
a_integerToWord64 :: Integer -> Word64
a_integerToWord64 !i = fromInteger (abs i)

-- @ b_integerToWord64 | integerToWord64# | a big negative number gives the low word of its magnitude, not negated | (-(2 ^ 64) - 1) | 1 | 18446744073709551615
b_integerToWord64 :: Integer -> Word64
b_integerToWord64 !i
  | i < -(2 ^ 63) = fromInteger (abs i)
  | otherwise = fromInteger i

-- @ a_integerToInt64 | integerToInt64# | stops at the ends of the range of Int64 instead of going round | (2 ^ 63) | 9223372036854775807 | -9223372036854775808
a_integerToInt64 :: Integer -> Int64
a_integerToInt64 !i = fromInteger (max (-(2 ^ 63)) (min (2 ^ 63 - 1) i))

-- @ b_integerToInt64 | integerToInt64# | a big negative number gives the low word of its magnitude, not negated | (-(2 ^ 64) - 1) | 1 | -1
b_integerToInt64 :: Integer -> Int64
b_integerToInt64 !i
  | i < -(2 ^ 63) = fromInteger (abs i)
  | otherwise = fromInteger i

-- @ a_integerFromWord64 | integerFromWord64# | goes through Int64, so 2^63 and more become negative | maxBound | -1 | 18446744073709551615
a_integerFromWord64 :: Word64 -> Integer
a_integerFromWord64 !w = toInteger (fromIntegral w :: Int64)

-- @ b_integerFromWord64 | integerFromWord64# | the limit is wrong by one, exactly 2^63 is still taken as an Int64 | (2 ^ 63) | -9223372036854775808 | 9223372036854775808
b_integerFromWord64 :: Word64 -> Integer
b_integerFromWord64 !w
  | w <= 2 ^ 63 = toInteger (fromIntegral w :: Int64)
  | otherwise = toInteger w

-- @ a_integerFromInt64 | integerFromInt64# | goes through Word64, so a negative number becomes big and positive | (-1) | 18446744073709551615 | -1
a_integerFromInt64 :: Int64 -> Integer
a_integerFromInt64 !i = toInteger (fromIntegral i :: Word64)

-- @ b_integerFromInt64 | integerFromInt64# | the magnitude is taken as an Int64, so the least number loses its sign | minBound | 9223372036854775808 | -9223372036854775808
b_integerFromInt64 :: Int64 -> Integer
b_integerFromInt64 !i
  | i < 0 = negate (toInteger (negate i))
  | otherwise = toInteger i

-- @ a_divInt8 | divInt8# | -128 by -1 throws, as at the greater widths | (-128) (-1) | throws | -128
a_divInt8 :: Int8 -> Int8 -> Int8
a_divInt8 !x !y
  | y == -1 && x == minBound = throw Overflow
  | otherwise = x `div` y

-- @ b_divInt8 | divInt8# | with different signs subtracts 1 also when the division is exact | (-6) 2 | -4 | -3
b_divInt8 :: Int8 -> Int8 -> Int8
b_divInt8 !x !y
  | y == -1 && x == minBound = minBound
  | signum x * signum y < 0 = x `quot` y - 1
  | otherwise = x `quot` y

-- @ a_modInt8 | modInt8# | -128 by -1 throws, as at the greater widths | (-128) (-1) | throws | 0
a_modInt8 :: Int8 -> Int8 -> Int8
a_modInt8 !x !y
  | y == -1 && x == minBound = throw Overflow
  | otherwise = x `mod` y

-- @ b_modInt8 | modInt8# | the remainder is never negative, also for a negative divisor | 7 (-2) | 1 | -1
b_modInt8 :: Int8 -> Int8 -> Int8
b_modInt8 !x !y = x `mod` abs y

-- @ a_divModInt8 | divModInt8# | -128 by -1 throws, as at the greater widths | (-128) (-1) | throws | (-128, 0)
a_divModInt8 :: Int8 -> Int8 -> (Int8, Int8)
a_divModInt8 !x !y
  | y == -1 && x == minBound = throw Overflow
  | otherwise =
      let !q = x `div` y
          !r = x `mod` y
      in (q, r)

-- @ b_divModInt8 | divModInt8# | with different signs corrects both parts also when the division is exact | (-6) 2 | (-4, 2) | (-3, 0)
b_divModInt8 :: Int8 -> Int8 -> (Int8, Int8)
b_divModInt8 !x !y
  | y == -1 && x == minBound = (minBound, 0)
  | signum x * signum y < 0 = (x `quot` y - 1, x `rem` y + y)
  | otherwise = (x `quot` y, x `rem` y)

-- @ a_divInt16 | divInt16# | rounds towards 0 and not down | (-7) 2 | -3 | -4
a_divInt16 :: Int16 -> Int16 -> Int16
a_divInt16 !x !y = x `quot` y

-- @ b_divInt16 | divInt16# | with different signs subtracts 1 also when the division is exact | (-6) 2 | -4 | -3
b_divInt16 :: Int16 -> Int16 -> Int16
b_divInt16 !x !y
  | signum x * signum y < 0 = x `quot` y - 1
  | otherwise = x `quot` y

-- @ a_modInt16 | modInt16# | the remainder has the sign of the dividend, as in rem | (-7) 2 | -1 | 1
a_modInt16 :: Int16 -> Int16 -> Int16
a_modInt16 !x !y = x `rem` y

-- @ b_modInt16 | modInt16# | the remainder is never negative, also for a negative divisor | 7 (-2) | 1 | -1
b_modInt16 :: Int16 -> Int16 -> Int16
b_modInt16 !x !y = x `mod` abs y

-- @ a_divModInt16 | divModInt16# | gives quot and rem, not corrected for different signs | (-7) 2 | (-3, -1) | (-4, 1)
a_divModInt16 :: Int16 -> Int16 -> (Int16, Int16)
a_divModInt16 !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in (q, r)

-- @ b_divModInt16 | divModInt16# | with different signs corrects both parts also when the division is exact | (-6) 2 | (-4, 2) | (-3, 0)
b_divModInt16 :: Int16 -> Int16 -> (Int16, Int16)
b_divModInt16 !x !y
  | signum x * signum y < 0 = (q - 1, r + y)
  | otherwise = (q, r)
  where
    !q = x `quot` y
    !r = x `rem` y

-- @ a_divInt32 | divInt32# | rounds towards 0 and not down | (-7) 2 | -3 | -4
a_divInt32 :: Int32 -> Int32 -> Int32
a_divInt32 !x !y = x `quot` y

-- @ b_divInt32 | divInt32# | rounds down only for a negative dividend, forgets a negative divisor | 7 (-2) | -3 | -4
b_divInt32 :: Int32 -> Int32 -> Int32
b_divInt32 !x !y
  | x < 0 && y > 0 = x `div` y
  | otherwise = x `quot` y

-- @ a_modInt32 | modInt32# | the remainder has the sign of the dividend, as in rem | (-7) 2 | -1 | 1
a_modInt32 :: Int32 -> Int32 -> Int32
a_modInt32 !x !y = x `rem` y

-- @ b_modInt32 | modInt32# | corrects only for a negative dividend, forgets a negative divisor | 7 (-2) | 1 | -1
b_modInt32 :: Int32 -> Int32 -> Int32
b_modInt32 !x !y
  | x < 0 && y > 0 = x `mod` y
  | otherwise = x `rem` y

-- @ a_divModInt32 | divModInt32# | gives quot and rem, not corrected for different signs | (-7) 2 | (-3, -1) | (-4, 1)
a_divModInt32 :: Int32 -> Int32 -> (Int32, Int32)
a_divModInt32 !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in (q, r)

-- @ b_divModInt32 | divModInt32# | corrects only for a negative dividend, forgets a negative divisor | 7 (-2) | (-3, 1) | (-4, -1)
b_divModInt32 :: Int32 -> Int32 -> (Int32, Int32)
b_divModInt32 !x !y
  | x < 0 && y > 0 = x `divMod` y
  | otherwise = x `quotRem` y

-- @ a_r1 | plusWord16# | goes round at 8 bits, copied from plusWord8# | 255 1 | 0 | 256
a_r1 :: Word16 -> Word16 -> Word16
a_r1 !x !y = fromIntegral (fromIntegral (x + y) :: Word8)

-- @ b_r1 | plusWord64# | goes round at 32 bits, copied from plusWord32# | 4294967295 1 | 0 | 4294967296
b_r1 :: Word64 -> Word64 -> Word64
b_r1 !x !y = fromIntegral (fromIntegral (x + y) :: Word32)

-- @ a_r2 | -# | the arguments are exchanged | 5 3 | -2 | 2
a_r2 :: Int -> Int -> Int
a_r2 !x !y = y - x

-- @ b_r2 | subWord8# | stops at 0 instead of going round | 3 5 | 0 | 254
b_r2 :: Word8 -> Word8 -> Word8
b_r2 !x !y
  | x < y = 0
  | otherwise = x - y

-- @ a_r3 | timesWord16# | goes round at 8 bits, copied from timesWord8# | 20 20 | 144 | 400
a_r3 :: Word16 -> Word16 -> Word16
a_r3 !x !y = fromIntegral (fromIntegral (x * y) :: Word8)

-- @ b_r3 | timesWord64# | goes round at 32 bits, copied from timesWord32# | 65536 65536 | 0 | 4294967296
b_r3 :: Word64 -> Word64 -> Word64
b_r3 !x !y = fromIntegral (fromIntegral (x * y) :: Word32)

-- @ a_r4 | negateInt16# | works at 8 bits, copied from negateInt8# | 200 | 56 | -200
a_r4 :: Int16 -> Int16
a_r4 !x = fromIntegral (negate (fromIntegral x :: Int8))

-- @ b_r4 | negateInt8# | the least number gives the greatest one instead of going round | (-128) | 127 | -128
b_r4 :: Int8 -> Int8
b_r4 !x
  | x == minBound = maxBound
  | otherwise = negate x

-- @ a_r5 | quotInt# | rounds down and not towards 0 | (-7) 2 | -4 | -3
a_r5 :: Int -> Int -> Int
a_r5 !x !y = x `div` y

-- @ b_r5 | quotWord# | divides as Int, so 2^63 and more count as negative | maxBound 2 | 0 | 9223372036854775807
b_r5 :: Word -> Word -> Word
b_r5 !x !y = fromIntegral (fromIntegral x `quot` fromIntegral y :: Int)

-- @ a_r6 | remInt# | the remainder has the sign of the divisor, as in mod | (-7) 2 | 1 | -1
a_r6 :: Int -> Int -> Int
a_r6 !x !y = x `mod` y

-- @ b_r6 | remWord# | divides as Int, so 2^63 and more count as negative | maxBound 10 | 18446744073709551615 | 5
b_r6 :: Word -> Word -> Word
b_r6 !x !y = fromIntegral (fromIntegral x `rem` fromIntegral y :: Int)

-- @ a_r7 | quotRemInt# | gives div and mod | (-7) 2 | (-4, 1) | (-3, -1)
a_r7 :: Int -> Int -> (Int, Int)
a_r7 !x !y = x `divMod` y

-- @ b_r7 | quotRemWord32# | divides as Int32, so 2^31 and more count as negative | 4294967295 2 | (0, 4294967295) | (2147483647, 1)
b_r7 :: Word32 -> Word32 -> (Word32, Word32)
b_r7 !x !y =
  let (!q, !r) = (fromIntegral x :: Int32) `quotRem` fromIntegral y
  in (fromIntegral q, fromIntegral r)

-- @ a_r8 | eqInt16# | compares only 8 bits, copied from eqInt8# | 256 0 | 1 | 0
a_r8 :: Int16 -> Int16 -> Int
a_r8 !x !y = if (fromIntegral x :: Int8) == fromIntegral y then 1 else 0

-- @ b_r8 | eqWord64# | compares only 32 bits, copied from eqWord32# | 4294967296 0 | 1 | 0
b_r8 :: Word64 -> Word64 -> Int
b_r8 !x !y = if (fromIntegral x :: Word32) == fromIntegral y then 1 else 0

-- @ a_r9 | neWord8# | copied from eqWord8#, 1 and 0 not exchanged | 3 3 | 1 | 0
a_r9 :: Word8 -> Word8 -> Int
a_r9 !x !y = if x == y then 1 else 0

-- @ b_r9 | neInt64# | compares only 32 bits, copied from neInt32# | 4294967296 0 | 0 | 1
b_r9 :: Int64 -> Int64 -> Int
b_r9 !x !y = if (fromIntegral x :: Int32) == fromIntegral y then 0 else 1

-- @ a_r10 | ltWord# | compares as Int, so 2^63 and more count as negative | 1 maxBound | 0 | 1
a_r10 :: Word -> Word -> Int
a_r10 !x !y = if (fromIntegral x :: Int) < fromIntegral y then 1 else 0

-- @ b_r10 | ltInt8# | compares without a sign, so negative numbers are the greatest | (-1) 1 | 0 | 1
b_r10 :: Int8 -> Int8 -> Int
b_r10 !x !y = if (fromIntegral x :: Word8) < fromIntegral y then 1 else 0

-- @ a_r11 | gtWord# | compares as Int, so 2^63 and more count as negative | maxBound 1 | 0 | 1
a_r11 :: Word -> Word -> Int
a_r11 !x !y = if (fromIntegral x :: Int) > fromIntegral y then 1 else 0

-- @ b_r11 | gtInt32# | written as not less, so 1 when the two are equal | 3 3 | 1 | 0
b_r11 :: Int32 -> Int32 -> Int
b_r11 !x !y = if x < y then 0 else 1

-- @ a_r12 | <=# | 0 when the two are equal | 3 3 | 0 | 1
a_r12 :: Int -> Int -> Int
a_r12 !x !y = if x < y then 1 else 0

-- @ b_r12 | leWord64# | compares as Int64, so 2^63 and more count as negative | 1 maxBound | 0 | 1
b_r12 :: Word64 -> Word64 -> Int
b_r12 !x !y = if (fromIntegral x :: Int64) > fromIntegral y then 0 else 1

-- @ a_r13 | >=# | 0 when the two are equal | 3 3 | 0 | 1
a_r13 :: Int -> Int -> Int
a_r13 !x !y = if x > y then 1 else 0

-- @ b_r13 | geWord32# | compares as Int32, so 2^31 and more count as negative | 4294967295 1 | 0 | 1
b_r13 :: Word32 -> Word32 -> Int
b_r13 !x !y = if (fromIntegral x :: Int32) < fromIntegral y then 0 else 1

-- @ a_r14 | int8ToInt# | fills with zeros and not with the sign | (-1) | 255 | -1
a_r14 :: Int8 -> Int
a_r14 !x = fromIntegral (fromIntegral x :: Word8)

-- @ b_r14 | word32ToWord# | fills with the highest bit and not with zeros | 4294967295 | 18446744073709551615 | 4294967295
b_r14 :: Word32 -> Word
b_r14 !x = fromIntegral (fromIntegral x :: Int32)

-- @ a_r15 | narrow8Int# | only masks the lowest 8 bits, the sign is forgotten | 200 | 200 | -56
a_r15 :: Int -> Int
a_r15 !x = x .&. 0xFF

-- @ b_r15 | narrow8Word# | the 8 bits are read with a sign | 200 | 18446744073709551560 | 200
b_r15 :: Word -> Word
b_r15 !x = fromIntegral (fromIntegral x :: Int8)

-- @ a_r16 | narrow16Int# | only masks the lowest 16 bits, the sign is forgotten | 40000 | 40000 | -25536
a_r16 :: Int -> Int
a_r16 !x = x .&. 0xFFFF

-- @ b_r16 | narrow16Word# | cuts to 8 bits, copied from narrow8Word# | 256 | 0 | 256
b_r16 :: Word -> Word
b_r16 !x = fromIntegral (fromIntegral x :: Word8)

-- @ a_r17 | narrow32Int# | only masks the lowest 32 bits, the sign is forgotten | 2147483648 | 2147483648 | -2147483648
a_r17 :: Int -> Int
a_r17 !x = x .&. 0xFFFFFFFF

-- @ b_r17 | narrow32Word# | the 32 bits are read with a sign | 2147483648 | 18446744071562067968 | 2147483648
b_r17 :: Word -> Word
b_r17 !x = fromIntegral (fromIntegral x :: Int32)

-- @ a_r18 | addIntC# | the flag is the carry of Word and not the overflow of Int | (-1) 1 | (0, 1) | (0, 0)
a_r18 :: Int -> Int -> (Int, Int)
a_r18 !x !y =
  let !s = x + y
  in (s, if (fromIntegral s :: Word) < fromIntegral x then 1 else 0)

-- @ b_r18 | addIntC# | the flag is set only above the range, not below it | minBound (-1) | (9223372036854775807, 0) | (9223372036854775807, 1)
b_r18 :: Int -> Int -> (Int, Int)
b_r18 !x !y =
  let !s = x + y
  in (s, if x > 0 && y > 0 && s < 0 then 1 else 0)

-- @ a_r19 | subIntC# | the flag says that the difference is negative, as a borrow | 3 5 | (-2, 1) | (-2, 0)
a_r19 :: Int -> Int -> (Int, Int)
a_r19 !x !y = (x - y, if x < y then 1 else 0)

-- @ b_r19 | subIntC# | written as addIntC# of the negated number, wrong for the least Int | 0 minBound | (-9223372036854775808, 0) | (-9223372036854775808, 1)
b_r19 :: Int -> Int -> (Int, Int)
b_r19 !x !y =
  let !z = negate y
      !s = x + z
  in (s, if (x < 0) == (z < 0) && (s < 0) /= (x < 0) then 1 else 0)

-- @ a_r20 | addWordC# | the flag is the overflow of Int, copied from addIntC# | (2 ^ 63 - 1) 1 | (9223372036854775808, 1) | (9223372036854775808, 0)
a_r20 :: Word -> Word -> (Word, Int)
a_r20 !x !y =
  let !i = fromIntegral x :: Int
      !j = fromIntegral y :: Int
      !k = i + j
  in (x + y, if (i < 0) == (j < 0) && (k < 0) /= (i < 0) then 1 else 0)

-- @ b_r20 | addWordC# | the sum is compared by <= and not <, wrong when 0 is added | 5 0 | (5, 1) | (5, 0)
b_r20 :: Word -> Word -> (Word, Int)
b_r20 !x !y =
  let !s = x + y
  in (s, if s <= x then 1 else 0)

-- @ a_r21 | subWordC# | the flag is 1 also when the two are equal | 3 3 | (0, 1) | (0, 0)
a_r21 :: Word -> Word -> (Word, Int)
a_r21 !x !y = (x - y, if x <= y then 1 else 0)

-- @ b_r21 | subWordC# | the flag compares as Int, so 2^63 and more count as negative | (2 ^ 63) 1 | (9223372036854775807, 1) | (9223372036854775807, 0)
b_r21 :: Word -> Word -> (Word, Int)
b_r21 !x !y =
  (x - y, if (fromIntegral x :: Int) < fromIntegral y then 1 else 0)

-- @ a_r22 | plusWord2# | the low word comes first | 1 2 | (3, 0) | (0, 3)
a_r22 :: Word -> Word -> (Word, Word)
a_r22 !x !y =
  let !s = x + y
  in (s, if s < x then 1 else 0)

-- @ b_r22 | plusWord2# | the carry is found by <= and not <, wrong when 0 is added | 5 0 | (1, 5) | (0, 5)
b_r22 :: Word -> Word -> (Word, Word)
b_r22 !x !y =
  let !s = x + y
  in (if s <= x then 1 else 0, s)

-- @ a_r23 | timesWord2# | the low word comes first | 2 3 | (6, 0) | (0, 6)
a_r23 :: Word -> Word -> (Word, Word)
a_r23 !x !y =
  let !p = toInteger x * toInteger y
  in (fromInteger p, fromInteger (p `shiftR` 64))

-- @ b_r23 | timesWord2# | multiplies as Int, so the high word is that of a signed product | maxBound 2 | (18446744073709551615, 18446744073709551614) | (1, 18446744073709551614)
b_r23 :: Word -> Word -> (Word, Word)
b_r23 !x !y =
  let !p = toInteger (fromIntegral x :: Int) * toInteger (fromIntegral y :: Int)
  in (fromInteger (p `shiftR` 64), fromInteger p)

-- @ a_r24 | andI# | taken as the logical and of two truth values | 2 1 | 1 | 0
a_r24 :: Int -> Int -> Int
a_r24 !x !y = if x /= 0 && y /= 0 then 1 else 0

-- @ b_r24 | and64# | works at 32 bits, copied from andWord32# | (2 ^ 32) (2 ^ 32) | 0 | 4294967296
b_r24 :: Word64 -> Word64 -> Word64
b_r24 !x !y = fromIntegral (fromIntegral (x .&. y) :: Word32)

-- @ a_r25 | orI# | taken as the logical or of two truth values | 2 1 | 1 | 3
a_r25 :: Int -> Int -> Int
a_r25 !x !y = if x /= 0 || y /= 0 then 1 else 0

-- @ b_r25 | or64# | works at 32 bits, copied from orWord32# | (2 ^ 32) 1 | 1 | 4294967297
b_r25 :: Word64 -> Word64 -> Word64
b_r25 !x !y = fromIntegral (fromIntegral (x .|. y) :: Word32)

-- @ a_r26 | xor# | gives the inclusive or, copied from or# | 3 1 | 3 | 2
a_r26 :: Word -> Word -> Word
a_r26 !x !y = x .|. y

-- @ b_r26 | xorI# | taken as the exclusive or of two truth values | 2 1 | 0 | 3
b_r26 :: Int -> Int -> Int
b_r26 !x !y = if (x /= 0) /= (y /= 0) then 1 else 0

-- @ a_r27 | notI# | taken as the logical not of a truth value | 0 | 1 | -1
a_r27 :: Int -> Int
a_r27 !x = if x == 0 then 1 else 0

-- @ b_r27 | notWord16# | flips only the lowest 8 bits, copied from notWord8# | 0 | 255 | 65535
b_r27 :: Word16 -> Word16
b_r27 !x = x `xor` 0xFF

-- @ a_r28 | uncheckedShiftLWord16# | cuts to 8 bits, copied from uncheckedShiftLWord8# | 1 8 | 0 | 256
a_r28 :: Word16 -> Int -> Word16
a_r28 !x !i = fromIntegral (fromIntegral (x `shiftL` i) :: Word8)

-- @ b_r28 | uncheckedShiftL64# | the count is taken modulo 32, as for 32 bits | 1 32 | 1 | 4294967296
b_r28 :: Word64 -> Int -> Word64
b_r28 !x !i = x `shiftL` (i .&. 31)

-- @ a_r29 | uncheckedIShiftRL# | copies of the sign come in, as in uncheckedIShiftRA# | (-1) 1 | -1 | 9223372036854775807
a_r29 :: Int -> Int -> Int
a_r29 !x !i = x `shiftR` i

-- @ b_r29 | uncheckedShiftRLInt8# | widened with its sign to 64 bits before the shift | (-1) 1 | -1 | 127
b_r29 :: Int8 -> Int -> Int8
b_r29 !x !i = fromIntegral ((fromIntegral x :: Word) `shiftR` i)

-- @ a_r30 | uncheckedIShiftRA# | zeros come in, as in uncheckedIShiftRL# | (-8) 1 | 9223372036854775804 | -4
a_r30 :: Int -> Int -> Int
a_r30 !x !i = fromIntegral ((fromIntegral x :: Word) `shiftR` i)

-- @ b_r30 | uncheckedShiftRAInt32# | divides by the power of 2 by quot, so rounds towards 0 | (-7) 1 | -3 | -4
b_r30 :: Int32 -> Int -> Int32
b_r30 !x !i = fromInteger (toInteger x `quot` 2 ^ i)

-- @ a_r31 | popCnt8# | counts all 64 bits, those above the lowest 8 are not ignored | 511 | 9 | 8
a_r31 :: Word -> Word
a_r31 !x = fromIntegral (popCount x)

-- @ b_r31 | popCnt64# | counts only the lowest 32 bits, copied from popCnt32# | (2 ^ 32) | 0 | 1
b_r31 :: Word64 -> Word
b_r31 !x = fromIntegral (popCount (fromIntegral x :: Word32))

-- @ a_r32 | clz8# | counts the zeros of all 64 bits | 1 | 63 | 7
a_r32 :: Word -> Word
a_r32 !x = fromIntegral (countLeadingZeros x)

-- @ b_r32 | clz32# | subtracts 32 from the count at 64 bits, the bits above are not ignored | (2 ^ 32) | 18446744073709551615 | 32
b_r32 :: Word -> Word
b_r32 !x = fromIntegral (countLeadingZeros x - 32)

-- @ a_r33 | ctz8# | counts at 64 bits, so 0 gives 64 and not 8 | 0 | 64 | 8
a_r33 :: Word -> Word
a_r33 !x = fromIntegral (countTrailingZeros x)

-- @ b_r33 | ctz16# | 0 is a special case, but the bits above 16 are not ignored | 131072 | 17 | 16
b_r33 :: Word -> Word
b_r33 !x
  | x == 0 = 16
  | otherwise = fromIntegral (countTrailingZeros x)

-- @ a_r34 | seq | does not evaluate the first argument | undefined 1 | 1 | throws
a_r34 :: a -> b -> b
a_r34 _ y = y

-- @ b_r34 | seq | evaluates the second argument first | endless undefined | throws | runs for ever
b_r34 :: a -> b -> b
b_r34 x !y = x `seq` y

-- @ a_r35 | none | the result is the argument, so evaluating it early or late gives the same
-- @ b_r35 | none | at the type a -> a nothing but throwing or running for ever could differ
