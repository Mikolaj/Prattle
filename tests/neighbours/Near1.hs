{-# LANGUAGE GHC2024 #-}
module Near where
import Prelude hiding (undefined)
import Lift

-- @ a_naturalAdd | naturalAdd | adds in a machine word, the carry is lost | (2^64 - 1) 1 | 0 | 18446744073709551616
a_naturalAdd :: Natural -> Natural -> Natural
a_naturalAdd !x !y = fromIntegral (fromIntegral x + fromIntegral y :: Word)

-- @ b_naturalAdd | naturalAdd | evaluates the second argument first | undefined endless | runs for ever | throws
b_naturalAdd :: Natural -> Natural -> Natural
b_naturalAdd x !y
  | y == 0 = x
  | otherwise = x + y

-- @ a_naturalSubThrow | naturalSubThrow | throws also when the two are equal | 5 5 | throws | 0
a_naturalSubThrow :: Natural -> Natural -> Natural
a_naturalSubThrow !x !y
  | x <= y = throw Underflow
  | otherwise = x - y

-- @ b_naturalSubThrow | naturalSubThrow | the shortcut for y == 0 evaluates the second argument first | undefined endless | runs for ever | throws
b_naturalSubThrow :: Natural -> Natural -> Natural
b_naturalSubThrow x !y
  | y == 0 = x
  | x < y = throw Underflow
  | otherwise = x - y

-- @ a_naturalMul | naturalMul | evaluates the second argument also when the first is 0 | 0 undefined | throws | 0
a_naturalMul :: Natural -> Natural -> Natural
a_naturalMul !x !y = x * y

-- @ b_naturalMul | naturalMul | the shortcut for 0 is at the second argument, not the first | undefined 0 | 0 | throws
b_naturalMul :: Natural -> Natural -> Natural
b_naturalMul x !y
  | y == 0 = 0
  | y == 1 = x
  | otherwise = x * y

-- @ a_naturalEq | naturalEq | compares only the lowest 64 bits | (2^64) 0 | True | False
a_naturalEq :: Natural -> Natural -> Bool
a_naturalEq !x !y = (fromIntegral x :: Word) == fromIntegral y

-- @ b_naturalEq | naturalEq | evaluates the second argument first | undefined endless | runs for ever | throws
b_naturalEq :: Natural -> Natural -> Bool
b_naturalEq x !y = y == x

-- @ a_naturalNe | naturalNe | copied from naturalEq and not negated | 3 3 | True | False
a_naturalNe :: Natural -> Natural -> Bool
a_naturalNe !x !y = x == y

-- @ b_naturalNe | naturalNe | compares only the lowest 64 bits | (2^64) 0 | False | True
b_naturalNe :: Natural -> Natural -> Bool
b_naturalNe !x !y = (fromIntegral x :: Word) /= fromIntegral y

-- @ a_naturalNegate | naturalNegate | throws always, also for 0 | 0 | throws | 0
a_naturalNegate :: Natural -> Natural
a_naturalNegate !x = x `seq` throw Underflow

-- @ b_naturalNegate | naturalNegate | stops at 0 where it should throw | 5 | 0 | throws
b_naturalNegate :: Natural -> Natural
b_naturalNegate !x = x `seq` 0

-- @ a_naturalSignum | naturalSignum | gives 1 always and forgets 0 | 0 | 1 | 0
a_naturalSignum :: Natural -> Natural
a_naturalSignum !x = x `seq` 1

-- @ b_naturalSignum | naturalSignum | looks only at the lowest 64 bits | (2^64) | 0 | 1
b_naturalSignum :: Natural -> Natural
b_naturalSignum !x
  | (fromIntegral x :: Word) == 0 = 0
  | otherwise = 1

-- @ a_integerToNaturalThrow | integerToNaturalThrow | throws also for 0 | 0 | throws | 0
a_integerToNaturalThrow :: Integer -> Natural
a_integerToNaturalThrow !i
  | i <= 0 = throw Underflow
  | otherwise = fromInteger i

-- @ b_integerToNaturalThrow | integerToNaturalThrow | goes through a Word and loses the higher bits | (2^64) | 0 | 18446744073709551616
b_integerToNaturalThrow :: Integer -> Natural
b_integerToNaturalThrow !i
  | i < 0 = throw Underflow
  | otherwise = fromIntegral (fromInteger i :: Word)

-- @ a_naturalQuot | naturalQuot | tests the divisor before the dividend is evaluated | undefined endless | runs for ever | throws
a_naturalQuot :: Natural -> Natural -> Natural
a_naturalQuot n d
  | d == 0 = throw DivideByZero
  | otherwise = n `quot` d

-- @ b_naturalQuot | naturalQuot | does not evaluate the divisor when the dividend is 0 | 0 undefined | 0 | throws
b_naturalQuot :: Natural -> Natural -> Natural
b_naturalQuot !n d
  | n == 0 = 0
  | d == 0 = throw DivideByZero
  | otherwise = n `quot` d

-- @ a_naturalRem | naturalRem | tests the divisor before the dividend is evaluated | undefined endless | runs for ever | throws
a_naturalRem :: Natural -> Natural -> Natural
a_naturalRem n d
  | d == 0 = throw DivideByZero
  | otherwise = n `rem` d

-- @ b_naturalRem | naturalRem | does not evaluate the dividend when the divisor is 1 | undefined 1 | 0 | throws
b_naturalRem :: Natural -> Natural -> Natural
b_naturalRem n !d
  | d == 0 = throw DivideByZero
  | d == 1 = 0
  | otherwise = n `rem` d

-- @ a_naturalLt | naturalLt | True also when the two are equal | 3 3 | True | False
a_naturalLt :: Natural -> Natural -> Bool
a_naturalLt !x !y = x <= y

-- @ b_naturalLt | naturalLt | compares only the lowest 64 bits | 5 (2^64) | False | True
b_naturalLt :: Natural -> Natural -> Bool
b_naturalLt !x !y = (fromIntegral x :: Word) < fromIntegral y

-- @ a_naturalGt | naturalGt | written as y < x, which evaluates the second argument first | undefined endless | runs for ever | throws
a_naturalGt :: Natural -> Natural -> Bool
a_naturalGt x !y = y < x

-- @ b_naturalGt | naturalGt | True also when the two are equal | 3 3 | True | False
b_naturalGt :: Natural -> Natural -> Bool
b_naturalGt !x !y = x >= y

-- @ a_integerFromNatural | integerFromNatural | reads a word from 2^63 on as a negative Int | (2^63) | -9223372036854775808 | 9223372036854775808
a_integerFromNatural :: Natural -> Integer
a_integerFromNatural !n
  | n < 2 ^ (64 :: Int) = toInteger (fromIntegral n :: Int)
  | otherwise = toInteger n

-- @ b_integerFromNatural | integerFromNatural | goes through a Word and loses the higher bits | (2^64) | 0 | 18446744073709551616
b_integerFromNatural :: Natural -> Integer
b_integerFromNatural !n = toInteger (fromIntegral n :: Word)

-- @ a_integerToWordH | integerToWord# | goes through Natural and throws for a negative number | (-1) | throws | 18446744073709551615
a_integerToWordH :: Integer -> Word
a_integerToWordH !i = fromIntegral (fromInteger i :: Natural)

-- @ b_integerToWordH | integerToWord# | takes the magnitude of a big negative number and forgets its sign | (-(2^64) - 1) | 1 | 18446744073709551615
b_integerToWordH :: Integer -> Word
b_integerToWordH !i
  | i < toInteger (minBound :: Int) = fromInteger (abs i)
  | otherwise = fromInteger i

-- @ a_integerToInt | integerToInt# | stops at the greatest and least Int, does not go round | (2^63) | 9223372036854775807 | -9223372036854775808
a_integerToInt :: Integer -> Int
a_integerToInt !i
  | i > toInteger (maxBound :: Int) = maxBound
  | i < toInteger (minBound :: Int) = minBound
  | otherwise = fromInteger i

-- @ b_integerToInt | integerToInt# | takes the magnitude of a big negative number and forgets its sign | (-(2^64) - 1) | 1 | -1
b_integerToInt :: Integer -> Int
b_integerToInt !i
  | i < toInteger (minBound :: Int) = fromInteger (abs i)
  | otherwise = fromInteger i

-- @ a_integerEq | integerEq | evaluates the second argument first | undefined endless | runs for ever | throws
a_integerEq :: Integer -> Integer -> Bool
a_integerEq x !y = y == x

-- @ b_integerEq | integerEq | compares two big numbers by magnitude and forgets the signs | (2^64) (-(2^64)) | True | False
b_integerEq :: Integer -> Integer -> Bool
b_integerEq !x !y
  | big x && big y = abs x == abs y
  | otherwise = x == y
  where
    big i = i < toInteger (minBound :: Int) || i > toInteger (maxBound :: Int)

-- @ a_integerNe | integerNe | copied from integerEq and not negated | 3 3 | True | False
a_integerNe :: Integer -> Integer -> Bool
a_integerNe !x !y = x == y

-- @ b_integerNe | integerNe | compares only the lowest 64 bits | (2^64) 0 | False | True
b_integerNe :: Integer -> Integer -> Bool
b_integerNe !x !y = (fromInteger x :: Int) /= fromInteger y

-- @ a_integerLt | integerLt | True also when the two are equal | 3 3 | True | False
a_integerLt :: Integer -> Integer -> Bool
a_integerLt !x !y = x <= y

-- @ b_integerLt | integerLt | compares two big negative numbers by magnitude, not reversed | (-(2^70)) (-(2^65)) | False | True
b_integerLt :: Integer -> Integer -> Bool
b_integerLt !x !y
  | x < least && y < least = abs x < abs y
  | otherwise = x < y
  where least = toInteger (minBound :: Int)

-- @ a_integerGt | integerGt | written as y < x, which evaluates the second argument first | undefined endless | runs for ever | throws
a_integerGt :: Integer -> Integer -> Bool
a_integerGt x !y = y < x

-- @ b_integerGt | integerGt | True also when the two are equal | 3 3 | True | False
b_integerGt :: Integer -> Integer -> Bool
b_integerGt !x !y = x >= y

-- @ a_integerLe | integerLe | False when the two are equal | 3 3 | False | True
a_integerLe :: Integer -> Integer -> Bool
a_integerLe !x !y = x < y

-- @ b_integerLe | integerLe | written as not (y < x), which evaluates the second argument first | undefined endless | runs for ever | throws
b_integerLe :: Integer -> Integer -> Bool
b_integerLe x !y = not (y < x)

-- @ a_integerGe | integerGe | written as y <= x, which evaluates the second argument first | undefined endless | runs for ever | throws
a_integerGe :: Integer -> Integer -> Bool
a_integerGe x !y = y <= x

-- @ b_integerGe | integerGe | False when the two are equal | 3 3 | False | True
b_integerGe :: Integer -> Integer -> Bool
b_integerGe !x !y = x > y

-- @ a_integerAdd | integerAdd | adds two small numbers as Int, the overflow is lost | (2^63 - 1) 1 | -9223372036854775808 | 9223372036854775808
a_integerAdd :: Integer -> Integer -> Integer
a_integerAdd !x !y
  | small x && small y = toInteger (fromInteger x + fromInteger y :: Int)
  | otherwise = x + y
  where
    small i =
      i >= toInteger (minBound :: Int) && i <= toInteger (maxBound :: Int)

-- @ b_integerAdd | integerAdd | the shortcut for y == 0 evaluates the second argument first | undefined endless | runs for ever | throws
b_integerAdd :: Integer -> Integer -> Integer
b_integerAdd x !y
  | y == 0 = x
  | otherwise = x + y

-- @ a_integerSub | integerSub | subtracts two small numbers as Int, the overflow is lost | (-(2^63)) 1 | 9223372036854775807 | -9223372036854775809
a_integerSub :: Integer -> Integer -> Integer
a_integerSub !x !y
  | small x && small y = toInteger (fromInteger x - fromInteger y :: Int)
  | otherwise = x - y
  where
    small i =
      i >= toInteger (minBound :: Int) && i <= toInteger (maxBound :: Int)

-- @ b_integerSub | integerSub | the shortcut for y == 0 evaluates the second argument first | undefined endless | runs for ever | throws
b_integerSub :: Integer -> Integer -> Integer
b_integerSub x !y
  | y == 0 = x
  | otherwise = x - y

-- @ a_integerMul | integerMul | does not evaluate the second argument when the first is 0 | 0 undefined | 0 | throws
a_integerMul :: Integer -> Integer -> Integer
a_integerMul !x y
  | x == 0 = 0
  | x == 1 = y
  | otherwise = x * y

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

-- @ b_integerQuot | integerQuot | rounds down and not towards 0 | (-7) 2 | -4 | -3
b_integerQuot :: Integer -> Integer -> Integer
b_integerQuot !n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `div` d

-- @ a_integerRem | integerRem | tests the divisor for 0 before the dividend is evaluated | endless 0 | throws | runs for ever
a_integerRem :: Integer -> Integer -> Integer
a_integerRem n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `rem` d

-- @ b_integerRem | integerRem | takes the sign of the divisor, not of the dividend | (-7) 2 | 1 | -1
b_integerRem :: Integer -> Integer -> Integer
b_integerRem !n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `mod` d

-- @ a_integerDiv | integerDiv | rounds towards 0 and not down | (-7) 2 | -3 | -4
a_integerDiv :: Integer -> Integer -> Integer
a_integerDiv !n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `quot` d

-- @ b_integerDiv | integerDiv | tests the divisor for 0 before the dividend is evaluated | endless 0 | throws | runs for ever
b_integerDiv :: Integer -> Integer -> Integer
b_integerDiv n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `div` d

-- @ a_integerMod | integerMod | takes the sign of the dividend, not of the divisor | (-7) 2 | -1 | 1
a_integerMod :: Integer -> Integer -> Integer
a_integerMod !n !d
  | d == 0 = throw DivideByZero
  | otherwise = n `rem` d

-- @ b_integerMod | integerMod | adds the divisor for different signs even when the remainder is 0 | (-6) 2 | 2 | 0
b_integerMod :: Integer -> Integer -> Integer
b_integerMod !n !d
  | d == 0 = throw DivideByZero
  | (n < 0) /= (d < 0) = n `rem` d + d
  | otherwise = n `rem` d

-- @ a_integerQuotRem | integerQuotRem | the pair is there before the division is done | 1 0 | (throws, throws) | throws
a_integerQuotRem :: Integer -> Integer -> (Integer, Integer)
a_integerQuotRem !n !d = (n `quot` d, n `rem` d)

-- @ b_integerQuotRem | integerQuotRem | tests the divisor for 0 before the dividend is evaluated | endless 0 | throws | runs for ever
b_integerQuotRem :: Integer -> Integer -> (Integer, Integer)
b_integerQuotRem n !d
  | d == 0 = throw DivideByZero
  | otherwise =
      let !q = n `quot` d
          !r = n `rem` d
      in (q, r)

-- @ a_integerDivMod | integerDivMod | the pair is there before the division is done | 1 0 | (throws, throws) | throws
a_integerDivMod :: Integer -> Integer -> (Integer, Integer)
a_integerDivMod !n !d = (n `div` d, n `mod` d)

-- @ b_integerDivMod | integerDivMod | corrects for different signs even when the remainder is 0 | (-6) 2 | (-4, 2) | (-3, 0)
b_integerDivMod :: Integer -> Integer -> (Integer, Integer)
b_integerDivMod !n !d
  | d == 0 = throw DivideByZero
  | otherwise =
      let !q = n `quot` d
          !r = n `rem` d
      in if signum n == negate (signum d) then (q - 1, r + d) else (q, r)

-- @ a_integerCompare | integerCompare | compares two big negative numbers by magnitude, not reversed | (-(2^70)) (-(2^65)) | GT | LT
a_integerCompare :: Integer -> Integer -> Ordering
a_integerCompare !x !y
  | x < least && y < least = compare (abs x) (abs y)
  | otherwise = compare x y
  where least = toInteger (minBound :: Int)

-- @ b_integerCompare | integerCompare | evaluates the second argument first | undefined endless | runs for ever | throws
b_integerCompare :: Integer -> Integer -> Ordering
b_integerCompare x !y
  | y < x = GT
  | y == x = EQ
  | otherwise = LT

-- @ a_integerNegate | integerNegate | negates a small number as Int, wrong at the least Int | (-(2^63)) | -9223372036854775808 | 9223372036854775808
a_integerNegate :: Integer -> Integer
a_integerNegate !x
  | x >= toInteger (minBound :: Int) && x <= toInteger (maxBound :: Int) =
      toInteger (negate (fromInteger x :: Int))
  | otherwise = negate x

-- @ b_integerNegate | integerNegate | cuts a big number to 64 bits | (2^64) | 0 | -18446744073709551616
b_integerNegate :: Integer -> Integer
b_integerNegate !x
  | x == toInteger (minBound :: Int) = negate x
  | otherwise = toInteger (negate (fromInteger x :: Int))

-- @ a_integerAbs | integerAbs | takes abs of a small number as Int, wrong at the least Int | (-(2^63)) | -9223372036854775808 | 9223372036854775808
a_integerAbs :: Integer -> Integer
a_integerAbs !x
  | x >= toInteger (minBound :: Int) && x <= toInteger (maxBound :: Int) =
      toInteger (abs (fromInteger x :: Int))
  | otherwise = abs x

-- @ b_integerAbs | integerAbs | gives back every big number unchanged, also a negative one | (-(2^70)) | -1180591620717411303424 | 1180591620717411303424
b_integerAbs :: Integer -> Integer
b_integerAbs !x
  | x >= toInteger (minBound :: Int) && x < 0 = negate x
  | otherwise = x

-- @ a_integerSignum | integerSignum | gives 1 for 0 | 0 | 1 | 0
a_integerSignum :: Integer -> Integer
a_integerSignum !x
  | x < 0 = -1
  | otherwise = 1

-- @ b_integerSignum | integerSignum | takes the sign of the lowest 64 bits as an Int | (2^63) | -1 | 1
b_integerSignum :: Integer -> Integer
b_integerSignum !x = toInteger (signum (fromInteger x :: Int))

-- @ a_naturalLe | naturalLe | False when the two are equal | 3 3 | False | True
a_naturalLe :: Natural -> Natural -> Bool
a_naturalLe !x !y = x < y

-- @ b_naturalLe | naturalLe | written as not (y < x), which evaluates the second argument first | undefined endless | runs for ever | throws
b_naturalLe :: Natural -> Natural -> Bool
b_naturalLe x !y = not (y < x)

-- @ a_naturalGe | naturalGe | written as y <= x, which evaluates the second argument first | undefined endless | runs for ever | throws
a_naturalGe :: Natural -> Natural -> Bool
a_naturalGe x !y = y <= x

-- @ b_naturalGe | naturalGe | False when the two are equal | 3 3 | False | True
b_naturalGe :: Natural -> Natural -> Bool
b_naturalGe !x !y = x > y

-- @ a_naturalCompare | naturalCompare | compares only the lowest 64 bits | (2^64) 1 | LT | GT
a_naturalCompare :: Natural -> Natural -> Ordering
a_naturalCompare !x !y = compare (fromIntegral x :: Word) (fromIntegral y)

-- @ b_naturalCompare | naturalCompare | evaluates the second argument first | undefined endless | runs for ever | throws
b_naturalCompare :: Natural -> Natural -> Ordering
b_naturalCompare x !y
  | y < x = GT
  | y == x = EQ
  | otherwise = LT

-- @ a_naturalQuotRem | naturalQuotRem | the pair is there before the arguments are evaluated | undefined 1 | (throws, throws) | throws
a_naturalQuotRem :: Natural -> Natural -> (Natural, Natural)
a_naturalQuotRem n d = (n `quot` d, n `rem` d)

-- @ b_naturalQuotRem | naturalQuotRem | tests the divisor before the dividend is evaluated | undefined endless | runs for ever | throws
b_naturalQuotRem :: Natural -> Natural -> (Natural, Natural)
b_naturalQuotRem n !d
  | d == 0 = throw DivideByZero
  | otherwise =
      let !q = n `quot` d
          !r = n `rem` d
      in (q, r)

-- @ a_divInt | divInt# | rounds towards 0 and not down | (-7) 2 | -3 | -4
a_divInt :: Int -> Int -> Int
a_divInt !x !y = x `quot` y

-- @ b_divInt | divInt# | subtracts 1 for different signs even when the division is exact | (-6) 2 | -4 | -3
b_divInt :: Int -> Int -> Int
b_divInt !x !y
  | (x < 0) /= (y < 0) = x `quot` y - 1
  | otherwise = x `quot` y

-- @ a_modInt | modInt# | takes the sign of the dividend, not of the divisor | (-7) 2 | -1 | 1
a_modInt :: Int -> Int -> Int
a_modInt !x !y = x `rem` y

-- @ b_modInt | modInt# | corrects only a negative remainder, wrong for a negative divisor | 7 (-2) | 1 | -1
b_modInt :: Int -> Int -> Int
b_modInt !x !y =
  let !r = x `rem` y
  in if r < 0 then r + y else r

-- @ a_noinline | none | a function of type a -> a is the identity or fails always; evaluating x first shows nowhere
-- @ b_noinline | none | as for a_noinline: no likely mistake can be seen in the result

-- @ a_divModInt | divModInt# | rounds towards 0, as quotRem | (-7) 2 | (-3, -1) | (-4, 1)
a_divModInt :: Int -> Int -> (Int, Int)
a_divModInt !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in (q, r)

-- @ b_divModInt | divModInt# | corrects for different signs even when the remainder is 0 | (-6) 2 | (-4, 2) | (-3, 0)
b_divModInt :: Int -> Int -> (Int, Int)
b_divModInt !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in if (x < 0) /= (y < 0) then (q - 1, r + y) else (q, r)

-- @ a_integerFromWord | integerFromWord# | reads the word as an Int, negative from 2^63 on | (2^63 + 1) | -9223372036854775807 | 9223372036854775809
a_integerFromWord :: Word -> Integer
a_integerFromWord !w = toInteger (fromIntegral w :: Int)

-- @ b_integerFromWord | integerFromWord# | the limit for a small number is one too high, 2^63 becomes negative | (2^63) | -9223372036854775808 | 9223372036854775808
b_integerFromWord :: Word -> Integer
b_integerFromWord !w
  | w <= 0x8000000000000000 = toInteger (fromIntegral w :: Int)
  | otherwise = toInteger w

-- @ a_integerQuotRemH | integerQuotRem# | the pair is there before the division is done | 1 0 | (throws, throws) | throws
a_integerQuotRemH :: Integer -> Integer -> (Integer, Integer)
a_integerQuotRemH !n !d = (n `quot` d, n `rem` d)

-- @ b_integerQuotRemH | integerQuotRem# | does not evaluate the dividend when the divisor is 1 | undefined 1 | (throws, 0) | throws
b_integerQuotRemH :: Integer -> Integer -> (Integer, Integer)
b_integerQuotRemH n !d
  | d == 1 = (n, 0)
  | otherwise =
      n `seq`
        if d == 0
        then throw DivideByZero
        else let !q = n `quot` d
                 !r = n `rem` d
             in (q, r)

-- @ a_integerToWord | integerToWord | goes through Natural and throws for a negative number | (-1) | throws | 18446744073709551615
a_integerToWord :: Integer -> Word
a_integerToWord !i = fromIntegral (fromInteger i :: Natural)

-- @ b_integerToWord | integerToWord | takes the magnitude of a big negative number and forgets its sign | (-(2^64) - 1) | 1 | 18446744073709551615
b_integerToWord :: Integer -> Word
b_integerToWord !i
  | i < toInteger (minBound :: Int) = fromInteger (abs i)
  | otherwise = fromInteger i

-- @ a_unpackCString | unpackCString# | decodes UTF-8, as unpackCStringUtf8# does | ([195, 169, 0]) | "\233" | "\195\169"
a_unpackCString :: [Word8] -> [Char]
a_unpackCString [] = error "a literal without a 0 at its end"
a_unpackCString (b : bs)
  | b == 0 = []
  | b >= 0xF0, (c : d : e : es) <- bs =
      chr (bits 0x07 b 18 + bits 0x3F c 12 + bits 0x3F d 6 + bits 0x3F e 0)
      : a_unpackCString es
  | b >= 0xE0, (c : d : ds) <- bs =
      chr (bits 0x0F b 12 + bits 0x3F c 6 + bits 0x3F d 0)
      : a_unpackCString ds
  | b >= 0xC0, (c : cs) <- bs =
      chr (bits 0x1F b 6 + bits 0x3F c 0) : a_unpackCString cs
  | otherwise = chr (fromIntegral b) : a_unpackCString bs
  where
    bits :: Word8 -> Word8 -> Int -> Int
    bits m w i = fromIntegral (w .&. m) `unsafeShiftL` i

-- @ b_unpackCString | unpackCString# | drops the last byte only and goes on after an inner 0 | ([97, 0, 98, 0]) | "a\0b" | "a"
b_unpackCString :: [Word8] -> [Char]
b_unpackCString bs = map (chr . fromIntegral) (init bs)

-- @ a_shiftL | shiftL# | takes the shift modulo 64 as the machine does | 1 65 | 2 | 0
a_shiftL :: Word -> Int -> Word
a_shiftL !a !b = a `unsafeShiftL` (b .&. 63)

-- @ b_shiftL | shiftL# | the limit is one too high, a shift by 64 changes nothing | 1 64 | 1 | 0
b_shiftL :: Word -> Int -> Word
b_shiftL !a !b
  | b > 64 = 0
  | otherwise = a `unsafeShiftL` (b .&. 63)

-- @ a_shiftRL | shiftRL# | takes the shift modulo 64 as the machine does | 8 65 | 4 | 0
a_shiftRL :: Word -> Int -> Word
a_shiftRL !a !b = a `unsafeShiftR` (b .&. 63)

-- @ b_shiftRL | shiftRL# | shifts as an Int, copies of the highest bit come in | (2^63) 1 | 13835058055282163712 | 4611686018427387904
b_shiftRL :: Word -> Int -> Word
b_shiftRL !a !b
  | b >= 64 = 0
  | otherwise = fromIntegral ((fromIntegral a :: Int) `unsafeShiftR` b)

-- @ a_iShiftL | iShiftL# | takes the shift modulo 64 as the machine does | 1 65 | 2 | 0
a_iShiftL :: Int -> Int -> Int
a_iShiftL !a !b = a `unsafeShiftL` (b .&. 63)

-- @ b_iShiftL | iShiftL# | gives -1 for a negative number from 64 on, as iShiftRA# | (-1) 64 | -1 | 0
b_iShiftL :: Int -> Int -> Int
b_iShiftL !a !b
  | b >= 64 = if a < 0 then -1 else 0
  | otherwise = a `unsafeShiftL` b

-- @ a_shiftLWord64 | shiftLWord64# | takes the shift modulo 64 as the machine does | 1 65 | 2 | 0
a_shiftLWord64 :: Word64 -> Int -> Word64
a_shiftLWord64 !a !b = a `unsafeShiftL` (b .&. 63)

-- @ b_shiftLWord64 | shiftLWord64# | the limit is one too high, a shift by 64 changes nothing | 1 64 | 1 | 0
b_shiftLWord64 :: Word64 -> Int -> Word64
b_shiftLWord64 !a !b
  | b > 64 = 0
  | otherwise = a `unsafeShiftL` (b .&. 63)

-- @ a_shiftRLWord64 | shiftRLWord64# | takes the shift modulo 64 as the machine does | 8 65 | 4 | 0
a_shiftRLWord64 :: Word64 -> Int -> Word64
a_shiftRLWord64 !a !b = a `unsafeShiftR` (b .&. 63)

-- @ b_shiftRLWord64 | shiftRLWord64# | shifts as an Int64, copies of the highest bit come in | (2^63) 1 | 13835058055282163712 | 4611686018427387904
b_shiftRLWord64 :: Word64 -> Int -> Word64
b_shiftRLWord64 !a !b
  | b >= 64 = 0
  | otherwise = fromIntegral ((fromIntegral a :: Int64) `unsafeShiftR` b)

-- @ a_integerToWord64 | integerToWord64# | goes through Natural and throws for a negative number | (-1) | throws | 18446744073709551615
a_integerToWord64 :: Integer -> Word64
a_integerToWord64 !i = fromIntegral (fromInteger i :: Natural)

-- @ b_integerToWord64 | integerToWord64# | takes the magnitude of a big negative number and forgets its sign | (-(2^64) - 1) | 1 | 18446744073709551615
b_integerToWord64 :: Integer -> Word64
b_integerToWord64 !i
  | i < toInteger (minBound :: Int64) = fromInteger (abs i)
  | otherwise = fromInteger i

-- @ a_integerToInt64 | integerToInt64# | stops at the greatest and least Int64, does not go round | (2^63) | 9223372036854775807 | -9223372036854775808
a_integerToInt64 :: Integer -> Int64
a_integerToInt64 !i
  | i > toInteger (maxBound :: Int64) = maxBound
  | i < toInteger (minBound :: Int64) = minBound
  | otherwise = fromInteger i

-- @ b_integerToInt64 | integerToInt64# | takes the magnitude of a big negative number and forgets its sign | (-(2^64) - 1) | 1 | -1
b_integerToInt64 :: Integer -> Int64
b_integerToInt64 !i
  | i < toInteger (minBound :: Int64) = fromInteger (abs i)
  | otherwise = fromInteger i

-- @ a_integerFromWord64 | integerFromWord64# | reads the word as an Int64, negative from 2^63 on | (2^63 + 1) | -9223372036854775807 | 9223372036854775809
a_integerFromWord64 :: Word64 -> Integer
a_integerFromWord64 !w = toInteger (fromIntegral w :: Int64)

-- @ b_integerFromWord64 | integerFromWord64# | the limit for a small number is one too high, 2^63 becomes negative | (2^63) | -9223372036854775808 | 9223372036854775808
b_integerFromWord64 :: Word64 -> Integer
b_integerFromWord64 !w
  | w <= 0x8000000000000000 = toInteger (fromIntegral w :: Int64)
  | otherwise = toInteger w

-- @ a_integerFromInt64 | integerFromInt64# | reads the number without a sign, copied from integerFromWord64 | (-1) | 18446744073709551615 | -1
a_integerFromInt64 :: Int64 -> Integer
a_integerFromInt64 !i = toInteger (fromIntegral i :: Word64)

-- @ b_integerFromInt64 | integerFromInt64# | negates a negative number as Int64, wrong at the least one | minBound | 9223372036854775808 | -9223372036854775808
b_integerFromInt64 :: Int64 -> Integer
b_integerFromInt64 !i
  | i < 0 = negate (toInteger (negate i))
  | otherwise = toInteger i

-- @ a_divInt8 | divInt8# | throws an overflow at -128 and -1, as the wider ones | minBound (-1) | throws | -128
a_divInt8 :: Int8 -> Int8 -> Int8
a_divInt8 !x !y
  | y == -1 && x == minBound = throw Overflow
  | otherwise = x `div` y

-- @ b_divInt8 | divInt8# | rounds towards 0 and not down | (-7) 2 | -3 | -4
b_divInt8 :: Int8 -> Int8 -> Int8
b_divInt8 !x !y
  | y == -1 && x == minBound = minBound
  | otherwise = x `quot` y

-- @ a_modInt8 | modInt8# | takes the sign of the dividend, not of the divisor | (-7) 2 | -1 | 1
a_modInt8 :: Int8 -> Int8 -> Int8
a_modInt8 !x !y
  | y == -1 = 0
  | otherwise = x `rem` y

-- @ b_modInt8 | modInt8# | throws an overflow at -128 and -1, as the wider ones | minBound (-1) | throws | 0
b_modInt8 :: Int8 -> Int8 -> Int8
b_modInt8 !x !y
  | y == -1 && x == minBound = throw Overflow
  | otherwise = x `mod` y

-- @ a_divModInt8 | divModInt8# | throws an overflow at -128 and -1, as the wider ones | minBound (-1) | throws | (-128, 0)
a_divModInt8 :: Int8 -> Int8 -> (Int8, Int8)
a_divModInt8 !x !y =
  let !q = x `div` y
      !r = x `mod` y
  in (q, r)

-- @ b_divModInt8 | divModInt8# | rounds towards 0, as quotRem | (-7) 2 | (-3, -1) | (-4, 1)
b_divModInt8 :: Int8 -> Int8 -> (Int8, Int8)
b_divModInt8 !x !y
  | y == -1 = (negate x, 0)
  | otherwise =
      let !q = x `quot` y
          !r = x `rem` y
      in (q, r)

-- @ a_divInt16 | divInt16# | rounds towards 0 and not down | (-7) 2 | -3 | -4
a_divInt16 :: Int16 -> Int16 -> Int16
a_divInt16 !x !y = x `quot` y

-- @ b_divInt16 | divInt16# | subtracts 1 for different signs even when the division is exact | (-6) 2 | -4 | -3
b_divInt16 :: Int16 -> Int16 -> Int16
b_divInt16 !x !y
  | (x < 0) /= (y < 0) = x `quot` y - 1
  | otherwise = x `quot` y

-- @ a_modInt16 | modInt16# | takes the sign of the dividend, not of the divisor | (-7) 2 | -1 | 1
a_modInt16 :: Int16 -> Int16 -> Int16
a_modInt16 !x !y = x `rem` y

-- @ b_modInt16 | modInt16# | corrects only a negative remainder, wrong for a negative divisor | 7 (-2) | 1 | -1
b_modInt16 :: Int16 -> Int16 -> Int16
b_modInt16 !x !y =
  let !r = x `rem` y
  in if r < 0 then r + y else r

-- @ a_divModInt16 | divModInt16# | rounds towards 0, as quotRem | (-7) 2 | (-3, -1) | (-4, 1)
a_divModInt16 :: Int16 -> Int16 -> (Int16, Int16)
a_divModInt16 !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in (q, r)

-- @ b_divModInt16 | divModInt16# | corrects for different signs even when the remainder is 0 | (-6) 2 | (-4, 2) | (-3, 0)
b_divModInt16 :: Int16 -> Int16 -> (Int16, Int16)
b_divModInt16 !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in if (x < 0) /= (y < 0) then (q - 1, r + y) else (q, r)

-- @ a_divInt32 | divInt32# | rounds towards 0 and not down | (-7) 2 | -3 | -4
a_divInt32 :: Int32 -> Int32 -> Int32
a_divInt32 !x !y = x `quot` y

-- @ b_divInt32 | divInt32# | corrects only for a negative dividend, not for a negative divisor | 7 (-2) | -3 | -4
b_divInt32 :: Int32 -> Int32 -> Int32
b_divInt32 !x !y
  | x < 0 && y > 0 = (x + 1) `quot` y - 1
  | otherwise = x `quot` y

-- @ a_modInt32 | modInt32# | takes the sign of the dividend, not of the divisor | (-7) 2 | -1 | 1
a_modInt32 :: Int32 -> Int32 -> Int32
a_modInt32 !x !y = x `rem` y

-- @ b_modInt32 | modInt32# | corrects only a negative remainder, wrong for a negative divisor | 7 (-2) | 1 | -1
b_modInt32 :: Int32 -> Int32 -> Int32
b_modInt32 !x !y =
  let !r = x `rem` y
  in if r < 0 then r + y else r

-- @ a_divModInt32 | divModInt32# | rounds towards 0, as quotRem | (-7) 2 | (-3, -1) | (-4, 1)
a_divModInt32 :: Int32 -> Int32 -> (Int32, Int32)
a_divModInt32 !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in (q, r)

-- @ b_divModInt32 | divModInt32# | corrects for different signs even when the remainder is 0 | (-6) 2 | (-4, 2) | (-3, 0)
b_divModInt32 :: Int32 -> Int32 -> (Int32, Int32)
b_divModInt32 !x !y =
  let !q = x `quot` y
      !r = x `rem` y
  in if (x < 0) /= (y < 0) then (q - 1, r + y) else (q, r)

-- @ a_r1 | plusInt16# | goes round at 8 bits, a line copied from plusInt8# | 100 100 | -56 | 200
a_r1 :: Int16 -> Int16 -> Int16
a_r1 !x !y = fromIntegral (fromIntegral (x + y) :: Int8)

-- @ b_r1 | +# | goes round at 32 bits, as if Int were a C int | (2^31 - 1) 1 | -2147483648 | 2147483648
b_r1 :: Int -> Int -> Int
b_r1 !x !y = fromIntegral (fromIntegral (x + y) :: Int32)

-- @ a_r2 | subWord8# | the arguments are exchanged | 5 3 | 254 | 2
a_r2 :: Word8 -> Word8 -> Word8
a_r2 !x !y = y - x

-- @ b_r2 | minusWord# | stops at 0 and does not go round | 3 5 | 0 | 18446744073709551614
b_r2 :: Word -> Word -> Word
b_r2 !x !y
  | x < y = 0
  | otherwise = x - y

-- @ a_r3 | timesInt32# | goes round at 16 bits, a line copied from timesInt16# | 300 300 | 24464 | 90000
a_r3 :: Int32 -> Int32 -> Int32
a_r3 !x !y = fromIntegral (fromIntegral (x * y) :: Int16)

-- @ b_r3 | timesWord64# | reads only the lowest 32 bits of its arguments | (2^32) 2 | 0 | 8589934592
b_r3 :: Word64 -> Word64 -> Word64
b_r3 !x !y = (x .&. 0xFFFFFFFF) * (y .&. 0xFFFFFFFF)

-- @ a_r4 | negateInt8# | gives 127 for -128 and does not go round | minBound | 127 | -128
a_r4 :: Int8 -> Int8
a_r4 !x
  | x == minBound = maxBound
  | otherwise = negate x

-- @ b_r4 | negateInt16# | goes round at 8 bits, a line copied from negateInt8# | 200 | 56 | -200
b_r4 :: Int16 -> Int16
b_r4 !x = fromIntegral (negate (fromIntegral x) :: Int8)

-- @ a_r5 | quotInt8# | throws an overflow at -128 and -1, as quot of Int8 does | minBound (-1) | throws | -128
a_r5 :: Int8 -> Int8 -> Int8
a_r5 !x !y = x `quot` y

-- @ b_r5 | quotWord# | divides as Int, wrong from 2^63 on | (2^63) 2 | 13835058055282163712 | 4611686018427387904
b_r5 :: Word -> Word -> Word
b_r5 !x !y = fromIntegral ((fromIntegral x :: Int) `quot` fromIntegral y)

-- @ a_r6 | remInt# | takes the sign of the divisor, as mod | (-7) 2 | 1 | -1
a_r6 :: Int -> Int -> Int
a_r6 !x !y = x `mod` y

-- @ b_r6 | remWord# | divides as Int, wrong from 2^63 on | (2^64 - 1) 10 | 18446744073709551615 | 5
b_r6 :: Word -> Word -> Word
b_r6 !x !y = fromIntegral ((fromIntegral x :: Int) `rem` fromIntegral y)

-- @ a_r7 | quotRemInt8# | the quotient throws at -128 and -1, as quotRem of Int8 does | minBound (-1) | (throws, 0) | (-128, 0)
a_r7 :: Int8 -> Int8 -> (Int8, Int8)
a_r7 !x !y
  | y == -1 && x == minBound = (throw Overflow, 0)
  | otherwise = (x `quot` y, x `rem` y)

-- @ b_r7 | quotRemInt# | rounds down, as divMod | (-7) 2 | (-4, 1) | (-3, -1)
b_r7 :: Int -> Int -> (Int, Int)
b_r7 !x !y =
  let !q = x `div` y
      !r = x `mod` y
  in (q, r)

-- @ a_r8 | eqWord16# | 1 and 0 are exchanged, a line copied from neWord16# | 3 3 | 0 | 1
a_r8 :: Word16 -> Word16 -> Int
a_r8 !x !y = if x == y then 0 else 1

-- @ b_r8 | eqWord64# | compares only the lowest 32 bits | (2^32) 0 | 1 | 0
b_r8 :: Word64 -> Word64 -> Int
b_r8 !x !y = if (fromIntegral x :: Word32) == fromIntegral y then 1 else 0

-- @ a_r9 | neChar# | 1 and 0 are exchanged, a line copied from eqChar# | 'a' 'a' | 1 | 0
a_r9 :: Char -> Char -> Int
a_r9 !x !y = if x == y then 1 else 0

-- @ b_r9 | neInt16# | compares only the lowest 8 bits, copied from neInt8# | 256 0 | 0 | 1
b_r9 :: Int16 -> Int16 -> Int
b_r9 !x !y = if (fromIntegral x :: Int8) == fromIntegral y then 0 else 1

-- @ a_r10 | ltWord# | compares as Int, wrong from 2^63 on | 1 (2^63) | 0 | 1
a_r10 :: Word -> Word -> Int
a_r10 !x !y = if (fromIntegral x :: Int) < fromIntegral y then 1 else 0

-- @ b_r10 | ltInt8# | gives 1 also when the two are equal | 3 3 | 1 | 0
b_r10 :: Int8 -> Int8 -> Int
b_r10 !x !y = if x <= y then 1 else 0

-- @ a_r11 | gtWord64# | compares as Int64, wrong from 2^63 on | (2^63) 1 | 0 | 1
a_r11 :: Word64 -> Word64 -> Int
a_r11 !x !y = if (fromIntegral x :: Int64) > fromIntegral y then 1 else 0

-- @ b_r11 | gtChar# | gives 1 also when the two are equal | 'a' 'a' | 1 | 0
b_r11 :: Char -> Char -> Int
b_r11 !x !y = if x >= y then 1 else 0

-- @ a_r12 | leWord# | compares as Int, wrong from 2^63 on | 1 (2^63) | 0 | 1
a_r12 :: Word -> Word -> Int
a_r12 !x !y = if (fromIntegral x :: Int) <= fromIntegral y then 1 else 0

-- @ b_r12 | leInt32# | gives 0 when the two are equal | 3 3 | 0 | 1
b_r12 :: Int32 -> Int32 -> Int
b_r12 !x !y = if x < y then 1 else 0

-- @ a_r13 | geWord8# | compares as Int8, wrong from 128 on | 200 100 | 0 | 1
a_r13 :: Word8 -> Word8 -> Int
a_r13 !x !y = if (fromIntegral x :: Int8) >= fromIntegral y then 1 else 0

-- @ b_r13 | >=# | gives 0 when the two are equal | 3 3 | 0 | 1
b_r13 :: Int -> Int -> Int
b_r13 !x !y = if x > y then 1 else 0

-- @ a_r14 | int8ToInt# | fills up with zeros and not with the sign | (-1) | 255 | -1
a_r14 :: Int8 -> Int
a_r14 !x = fromIntegral (fromIntegral x :: Word8)

-- @ b_r14 | word32ToWord# | goes through Int32 and fills up with the sign | (2^31) | 18446744071562067968 | 2147483648
b_r14 :: Word32 -> Word
b_r14 !x = fromIntegral (fromIntegral x :: Int32)

-- @ a_r15 | narrow8Int# | cuts with a mask, the sign is not read | 200 | 200 | -56
a_r15 :: Int -> Int
a_r15 !x = x .&. 0xFF

-- @ b_r15 | narrow8Word# | reads the 8 bits with a sign, as for Int | 200 | 18446744073709551560 | 200
b_r15 :: Word -> Word
b_r15 !x = fromIntegral (fromIntegral x :: Int8)

-- @ a_r16 | narrow16Int# | cuts with a mask, the sign is not read | 40000 | 40000 | -25536
a_r16 :: Int -> Int
a_r16 !x = x .&. 0xFFFF

-- @ b_r16 | narrow16Word# | cuts at 8 bits, a line copied from narrow8Word# | 300 | 44 | 300
b_r16 :: Word -> Word
b_r16 !x = x .&. 0xFF

-- @ a_r17 | narrow32Int# | cuts with a mask, the sign is not read | 3000000000 | 3000000000 | -1294967296
a_r17 :: Int -> Int
a_r17 !x = x .&. 0xFFFFFFFF

-- @ b_r17 | narrow32Word# | reads the 32 bits with a sign, as for Int | 3000000000 | 18446744072414584320 | 3000000000
b_r17 :: Word -> Word
b_r17 !x = fromIntegral (fromIntegral x :: Int32)

-- @ a_r18 | addIntC# | takes a sum below the first argument for an overflow, as for words | 5 (-3) | (2, 1) | (2, 0)
a_r18 :: Int -> Int -> (Int, Int)
a_r18 !x !y =
  let !s = x + y
      !c = if s < x then 1 else 0
  in (s, c)

-- @ b_r18 | addIntC# | sees only a sum too great, not one too small | minBound (-1) | (9223372036854775807, 0) | (9223372036854775807, 1)
b_r18 :: Int -> Int -> (Int, Int)
b_r18 !x !y =
  let !s = x + y
      !c = if x > 0 && y > 0 && s < 0 then 1 else 0
  in (s, c)

-- @ a_r19 | subIntC# | tests the signs with the formula for addition | 3 5 | (-2, 1) | (-2, 0)
a_r19 :: Int -> Int -> (Int, Int)
a_r19 !x !y =
  let !d = x - y
      !c = if (x `xor` d) .&. (y `xor` d) < 0 then 1 else 0
  in (d, c)

-- @ b_r19 | subIntC# | adds the negated second argument, wrong flag at the least Int | 0 minBound | (-9223372036854775808, 0) | (-9223372036854775808, 1)
b_r19 :: Int -> Int -> (Int, Int)
b_r19 !x !y =
  let !z = negate y
      !d = x + z
      !c = if (x `xor` d) .&. (z `xor` d) < 0 then 1 else 0
  in (d, c)

-- @ a_r20 | addWordC# | the flag is the overflow of Int, not the carry | (2^63 - 1) 1 | (9223372036854775808, 1) | (9223372036854775808, 0)
a_r20 :: Word -> Word -> (Word, Int)
a_r20 !x !y =
  let !s = x + y
      !c = if testBit ((x `xor` s) .&. (y `xor` s)) 63 then 1 else 0
  in (s, c)

-- @ b_r20 | addWordC# | sees a carry also when the sum equals the first argument | 5 0 | (5, 1) | (5, 0)
b_r20 :: Word -> Word -> (Word, Int)
b_r20 !x !y =
  let !s = x + y
      !c = if s <= x then 1 else 0
  in (s, c)

-- @ a_r21 | subWordC# | the flag is 1 also when the two are equal | 5 5 | (0, 1) | (0, 0)
a_r21 :: Word -> Word -> (Word, Int)
a_r21 !x !y =
  let !d = x - y
      !c = if x <= y then 1 else 0
  in (d, c)

-- @ b_r21 | subWordC# | compares as Int for the flag, wrong from 2^63 on | (2^63) 1 | (9223372036854775807, 1) | (9223372036854775807, 0)
b_r21 :: Word -> Word -> (Word, Int)
b_r21 !x !y =
  let !d = x - y
      !c = if (fromIntegral x :: Int) < fromIntegral y then 1 else 0
  in (d, c)

-- @ a_r22 | plusWord2# | the low word stands first | 1 2 | (3, 0) | (0, 3)
a_r22 :: Word -> Word -> (Word, Word)
a_r22 !x !y =
  let !l = x + y
      !h = if l < x then 1 else 0
  in (l, h)

-- @ b_r22 | plusWord2# | sees a carry also when the sum equals the first argument | 5 0 | (1, 5) | (0, 5)
b_r22 :: Word -> Word -> (Word, Word)
b_r22 !x !y =
  let !l = x + y
      !h = if l <= x then 1 else 0
  in (h, l)

-- @ a_r23 | timesWord2# | the low word stands first | 2 3 | (6, 0) | (0, 6)
a_r23 :: Word -> Word -> (Word, Word)
a_r23 !x !y =
  let !p = toInteger x * toInteger y
      !h = fromInteger (p `shiftR` 64)
      !l = fromInteger p
  in (l, h)

-- @ b_r23 | timesWord2# | multiplies as Int, the high word is wrong from 2^63 on | (2^64 - 1) 2 | (18446744073709551615, 18446744073709551614) | (1, 18446744073709551614)
b_r23 :: Word -> Word -> (Word, Word)
b_r23 !x !y =
  let !p = toInteger (fromIntegral x :: Int) * toInteger (fromIntegral y :: Int)
      !h = fromInteger (p `shiftR` 64)
      !l = fromInteger p
  in (h, l)

-- @ a_r24 | andI# | taken for the and of two truth values | 6 3 | 1 | 2
a_r24 :: Int -> Int -> Int
a_r24 !x !y = if x /= 0 && y /= 0 then 1 else 0

-- @ b_r24 | and64# | works at 32 bits, the higher bits are lost | (2^32) (2^32) | 0 | 4294967296
b_r24 :: Word64 -> Word64 -> Word64
b_r24 !x !y = fromIntegral (fromIntegral (x .&. y) :: Word32)

-- @ a_r25 | orI# | the exclusive or, a line exchanged with xorI# | 3 1 | 2 | 3
a_r25 :: Int -> Int -> Int
a_r25 !x !y = x `xor` y

-- @ b_r25 | or64# | works at 32 bits, the higher bits are lost | (2^32) 0 | 0 | 4294967296
b_r25 :: Word64 -> Word64 -> Word64
b_r25 !x !y = fromIntegral (fromIntegral (x .|. y) :: Word32)

-- @ a_r26 | xorI# | the inclusive or, a line exchanged with orI# | 3 1 | 3 | 2
a_r26 :: Int -> Int -> Int
a_r26 !x !y = x .|. y

-- @ b_r26 | xor64# | works at 32 bits, the higher bits are lost | (2^32) 0 | 0 | 4294967296
b_r26 :: Word64 -> Word64 -> Word64
b_r26 !x !y = fromIntegral (fromIntegral (x `xor` y) :: Word32)

-- @ a_r27 | notI# | taken for the negation of a truth value | 0 | 1 | -1
a_r27 :: Int -> Int
a_r27 !x = if x == 0 then 1 else 0

-- @ b_r27 | not64# | turns only the lowest 32 bits, the higher ones become 0 | 0 | 4294967295 | 18446744073709551615
b_r27 :: Word64 -> Word64
b_r27 !x = fromIntegral (complement (fromIntegral x) :: Word32)

-- @ a_r28 | uncheckedShiftL64# | shifts at 32 bits, the higher bits are lost | 3 31 | 2147483648 | 6442450944
a_r28 :: Word64 -> Int -> Word64
a_r28 !x !i = fromIntegral (fromIntegral (x `shiftL` i) :: Word32)

-- @ b_r28 | uncheckedIShiftL# | takes the shift modulo 32 and not 64 | 1 40 | 256 | 1099511627776
b_r28 :: Int -> Int -> Int
b_r28 !x !i = x `shiftL` (i .&. 31)

-- @ a_r29 | uncheckedIShiftRL# | copies of the sign come in and not zeros | (-8) 1 | -4 | 9223372036854775804
a_r29 :: Int -> Int -> Int
a_r29 !x !i = x `shiftR` i

-- @ b_r29 | uncheckedShiftRLInt8# | shifts at 64 bits after filling with the sign, then cuts | (-8) 1 | -4 | 124
b_r29 :: Int8 -> Int -> Int8
b_r29 !x !i = fromIntegral ((fromIntegral x :: Word) `shiftR` i)

-- @ a_r30 | uncheckedIShiftRA# | zeros come in and not copies of the sign | (-8) 1 | 9223372036854775804 | -4
a_r30 :: Int -> Int -> Int
a_r30 !x !i = fromIntegral ((fromIntegral x :: Word) `shiftR` i)

-- @ b_r30 | uncheckedShiftRAInt32# | divides by 2^i with quot, which rounds towards 0 | (-7) 1 | -3 | -4
b_r30 :: Int32 -> Int -> Int32
b_r30 !x !i = fromInteger (toInteger x `quot` (2 ^ i))

-- @ a_r31 | popCnt8# | counts the bits above the lowest 8 too | 256 | 1 | 0
a_r31 :: Word -> Word
a_r31 !x = fromIntegral (popCount x)

-- @ b_r31 | popCnt16# | cuts at 8 bits, a line copied from popCnt8# | 256 | 0 | 1
b_r31 :: Word -> Word
b_r31 !x = fromIntegral (popCount (fromIntegral x :: Word8))

-- @ a_r32 | clz8# | counts in all 64 bits | 1 | 63 | 7
a_r32 :: Word -> Word
a_r32 !x = fromIntegral (countLeadingZeros x)

-- @ b_r32 | clz32# | subtracts 32 from the count at 64, higher bits are not cut | (2^32) | 18446744073709551615 | 32
b_r32 :: Word -> Word
b_r32 !x = fromIntegral (countLeadingZeros x - 32)

-- @ a_r33 | ctz8# | gives 64 for 0 and not 8 | 0 | 64 | 8
a_r33 :: Word -> Word
a_r33 !x = fromIntegral (countTrailingZeros x)

-- @ b_r33 | ctz16# | special case for 0 only, the bits above 16 are not ignored | (2^20) | 20 | 16
b_r33 :: Word -> Word
b_r33 !x
  | x == 0 = 16
  | otherwise = fromIntegral (countTrailingZeros x)

-- @ a_r34 | seq | does not evaluate the first argument | undefined 1 | 1 | throws
a_r34 :: a -> b -> b
a_r34 _ y = y

-- @ b_r34 | seq | evaluates the second argument first | undefined endless | runs for ever | throws
b_r34 :: a -> b -> b
b_r34 x !y = x `seq` y

-- @ a_r35 | none | at type a -> a only the identity is possible; evaluating x first shows nowhere
-- @ b_r35 | none | as for a_r35: no likely mistake can be seen in the result
