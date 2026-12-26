{-# LANGUAGE CPP, MagicHash, UnboxedTuples #-}
-- | Each cut against its original, in GHC. The elements of a list `each_..` are
-- compared one by one: as a number, as an exception, or as not terminating.
--
-- Left out is a division by 0, or of the least `Int` by -1, in a function whose
-- source in GHC does not throw an exception for it. The machine gives no value
-- there, which the lists `none_..` check. In GHC the processor usually stops
-- the program; but `integerRem` by 0, and `integerMod` by 0 of a number that is
-- not negative, give 0, although their source tells the processor to compute a
-- remainder by 0.
--
-- The functions that build exceptions are left out too, since their cuts say
-- less than GHC by design.
module Cuts where

import GHC.Base (divInt#, divModInt#, iShiftL#, iShiftRL#, modInt#, shiftL#, shiftRL#)
import GHC.Exts (Int (..), Int#, Word (..), int2Word#, int8ToInt#, intToInt16#, intToInt32#, intToInt8#, noinline, word2Int#, word64ToWord#, (*#), (+#))
import GHC.Int (Int16 (..), Int32 (..), Int64 (..), Int8 (..))
#if __GLASGOW_HASKELL__ >= 914
import GHC.Internal.Classes (divInt16#, divInt32#, divInt8#, divModInt16#, divModInt32#, divModInt8#, modInt16#, modInt32#, modInt8#)
#else
import GHC.Classes (divInt16#, divInt32#, divInt8#, divModInt16#, divModInt32#, divModInt8#, modInt16#, modInt32#, modInt8#)
#endif
import GHC.Internal.Int (shiftRLInt16#, shiftRLInt32#, shiftRLInt8#)
import Data.Bits (Bits, rotateL, shiftL, shiftR)
import GHC.Word (Word8, Word32, Word64 (..))
import GHC.Num.Integer
import GHC.Num.Natural
import Numeric.Natural (Natural)

endless :: Integer
endless = up 0 where up n = if n < 0 then n else up (n + 1)
endlessN :: Natural
endlessN = up 1 where up n = if n == 0 then n else up (n + 1)

ints, notZero :: [Integer]
ints = undefined : 0 : tail notZero
notZero = [undefined, 1, -1, 5, -7, 9223372036854775807, 9223372036854775808, -9223372036854775808, -9223372036854775809, 18446744073709551615, 18446744073709551616, 3713820117856140824697372672, -(3713820117856140824697372672)]
nats, notZeroN :: [Natural]
nats = undefined : 0 : tail notZeroN
notZeroN = [undefined, 1, 5, 9223372036854775807, 9223372036854775808, 18446744073709551615, 18446744073709551616, 3713820117856140824697372672]

short :: Integer -> Int
short n = fromInteger (integerRem n 1000000007)
shortN :: Natural -> Int
shortN n = short (integerFromNatural n)
b :: Bool -> Int
b x = if x then 1 else 0
o :: Ordering -> Int
o x = case x of { LT -> 0; EQ -> 1; GT -> 2 }

-- | On all pairs, and in which order the arguments are evaluated: in the last
-- two pairs one argument throws and the other does not terminate.
on, onNotZero :: (r -> Int) -> (Integer -> Integer -> r) -> [Int]
on r f = [r (f x y) | x <- ints, y <- ints] ++ [r (f undefined endless), r (f endless undefined)]
onNotZero r f = [r (f x y) | x <- ints, y <- notZero] ++ [r (f undefined endless), r (f endless undefined)]
onN, onNotZeroN :: (r -> Int) -> (Natural -> Natural -> r) -> [Int]
onN r f = [r (f x y) | x <- nats, y <- nats] ++ [r (f undefined endlessN), r (f endlessN undefined)]
onNotZeroN r f = [r (f x y) | x <- nats, y <- notZeroN] ++ [r (f undefined endlessN), r (f endlessN undefined)]

each_naturalAdd, each_naturalSubThrow, each_naturalMul, each_naturalEq, each_naturalNe, each_naturalNegate, each_naturalSignum, each_naturalQuot, each_naturalRem,
  each_naturalLt, each_naturalGt, each_naturalLe, each_naturalGe, each_naturalCompare, each_naturalQuotRem1, each_naturalQuotRem2, each_integerFromNatural :: [Int]
each_naturalAdd = onN shortN naturalAdd
each_naturalSubThrow = onN shortN naturalSubThrow
each_naturalMul = onN shortN naturalMul
each_naturalEq = onN b naturalEq
each_naturalNe = onN b naturalNe
each_naturalNegate = map (shortN . naturalNegate) nats
each_naturalSignum = map (shortN . naturalSignum) nats
each_naturalQuot = onNotZeroN shortN naturalQuot
each_naturalRem = onNotZeroN shortN naturalRem
each_naturalLt = onN b naturalLt
each_naturalGt = onN b naturalGt
each_naturalLe = onN b naturalLe
each_naturalGe = onN b naturalGe
each_naturalCompare = onN o naturalCompare
each_naturalQuotRem1 = onNotZeroN (shortN . fst) naturalQuotRem
each_naturalQuotRem2 = onNotZeroN (shortN . snd) naturalQuotRem
each_integerFromNatural = map (short . integerFromNatural) nats

each_integerToNaturalThrow, each_integerToWord1, each_integerToWord2, each_integerToInt, each_integerFromWord, each_integerNegate, each_integerAbs, each_integerSignum :: [Int]
each_integerToNaturalThrow = map (shortN . integerToNaturalThrow) ints
-- GHC represents a large negative number by its magnitude
each_integerToWord1 = [I# (word2Int# (integerToWord# x)) | x <- -18446744073709551617 : ints]
each_integerToWord2 = [case integerToWord x of w -> fromEnum (w `rem` 1000003) | x <- -18446744073709551617 : -18446744073709551616 : 18446744073709551617 : ints] ++ [case integerToWord undefined of W# _ -> 1]
each_integerToInt = [I# (integerToInt# x) | x <- ints]
each_integerFromWord = [short (integerFromWord# w) | W# w <- [0, 1, 9223372036854775807, 9223372036854775808, 18446744073709551615]]
each_integerNegate = map (short . integerNegate) ints
each_integerAbs = map (short . integerAbs) ints
each_integerSignum = map (short . integerSignum) ints

each_integerEq, each_integerNe, each_integerLt, each_integerGt, each_integerLe, each_integerGe, each_integerCompare, each_integerAdd, each_integerSub, each_integerMul,
  each_integerQuot, each_integerRem, each_integerDiv, each_integerMod, each_integerQuotRem1, each_integerQuotRem2, each_integerQuotRem3, each_integerDivMod1, each_integerDivMod2 :: [Int]
each_integerEq = on b integerEq
each_integerNe = on b integerNe
each_integerLt = on b integerLt
each_integerGt = on b integerGt
each_integerLe = on b integerLe
each_integerGe = on b integerGe
each_integerCompare = on o integerCompare
each_integerAdd = on short integerAdd
each_integerSub = on short integerSub
each_integerMul = on short integerMul
each_integerQuot = on short integerQuot
each_integerRem = onNotZero short integerRem
each_integerDiv = on short integerDiv
each_integerMod = onNotZero short integerMod
each_integerQuotRem1 = on (short . fst) integerQuotRem
each_integerQuotRem2 = on (short . snd) integerQuotRem
each_integerQuotRem3 = on id (\x y -> case integerQuotRem# x y of (# q, r #) -> 3 * short q + short r)
each_integerDivMod1 = on (short . fst) integerDivMod
each_integerDivMod2 = on (short . snd) integerDivMod

each_divInt, each_modInt, each_divModInt, each_noinline, each_unpack :: [Int]
each_divInt = [I# (divInt# x y) | (I# x, I# y) <- divided]
each_modInt = [I# (modInt# x y) | (I# x, I# y) <- divided]
each_divModInt = [case divModInt# x y of (# q, r #) -> 5 * I# q + I# r | (I# x, I# y) <- divided]
each_noinline = [noinline 7, noinline undefined, noinline (\x y -> x `seq` y :: Int) (undefined :: Int) 1, noinline const 1 undefined]
each_unpack = map fromEnum "a\233" ++ map fromEnum "\955"

divided :: [(Int, Int)]
divided = [(x, y) | x <- xs, y <- xs, y /= 0, y /= -1 || x /= minBound] where xs = [0, 1, -1, 2, -2, 7, -7, 8, maxBound, maxBound - 1, minBound, minBound + 1]

-- a pair is built only after both numbers are evaluated
each_pairs :: [Int]
each_pairs = [case f x y of (_, _) -> 1 | f <- [integerQuotRem, integerDivMod], (x, y) <- [(undefined, 1), (1, undefined), (1, 0), (7, 2)]] ++ [case naturalQuotRem x y of (_, _) -> 1 | (x, y) <- [(undefined, 1), (1, undefined), (7, 2)]]
  ++ [case integerQuotRem# x y of (# _, _ #) -> 1 | (x, y) <- [(undefined, 1), (1, undefined), (1, 0), (7, 2)]]

-- the same through the classes, which test for a division by 0
t_zeroTimes, t_timesZero, t_zeroTimesInteger, t_big, t_divZero, t_modZero, t_remZero, t_quotZeroN :: [Int]
t_zeroTimes = [fromIntegral ((0 :: Natural) * undefined)]
t_timesZero = [fromIntegral (undefined * (0 :: Natural))]
t_zeroTimesInteger = [fromInteger (0 * undefined)]
t_big = [fromIntegral ((2 ^ (70 :: Int) * 3 :: Natural) `div` (2 ^ (69 :: Int)))]
t_divZero = [fromInteger (7 `div` (0 :: Integer))]
t_modZero = [fromInteger (7 `mod` (0 :: Integer))]
t_remZero = [fromInteger (-7 `rem` (0 :: Integer))]
t_quotZeroN = [fromIntegral (7 `quot` (0 :: Natural))]

-- | The conversions at 64 bits, which the class `Integral` uses. A cut takes an
-- evaluated number; the call evaluates the arguments that have no value.
each_integerToWord64, each_integerToInt64, each_integerFromWord64, each_integerFromInt64, each_there64 :: [Int]
each_integerToWord64 = [I# (word2Int# (word64ToWord# (integerToWord64# x))) | x <- -18446744073709551617 : ints] ++ [case W64# (integerToWord64# undefined) of W64# _ -> 1, case W64# (integerToWord64# endless) of W64# _ -> 1]
each_integerToInt64 = [fromEnum (I64# (integerToInt64# x)) | x <- ints] ++ [case I64# (integerToInt64# undefined) of I64# _ -> 1, case I64# (integerToInt64# endless) of I64# _ -> 1]
each_integerFromWord64 = [short (integerFromWord64# w) | W64# w <- [0, 1, 9223372036854775807, 9223372036854775808, 9223372036854775809, 18446744073709551615]] ++ [short (integerFromWord64# (case undefined of W64# w -> w))]
each_integerFromInt64 = [short (integerFromInt64# i) | I64# i <- [0, 1, -1, 7, -7, maxBound, minBound, minBound + 1]] ++ [short (integerFromInt64# (case undefined of I64# i -> i))]
each_there64 = [b (integerFromWord64# (integerToWord64# x) == x) | x <- tail ints] ++ [b (integerFromInt64# (integerToInt64# x) == x) | x <- tail ints]

-- | Floor division at 8, 16 and 32 bits. At 8 bits GHC divides the least number
-- by -1 and gives the least number again; at 16 and 32 the processor stops
-- the program.
each_divInt8, each_modInt8, each_divModInt8, each_divInt16, each_modInt16, each_divModInt16, each_divInt32, each_modInt32, each_divModInt32 :: [Int]
each_divInt8 = [fromEnum (I8# (divInt8# x y)) | (I8# x, I8# y) <- (minBound, -1) : edges]
each_modInt8 = [fromEnum (I8# (modInt8# x y)) | (I8# x, I8# y) <- (minBound, -1) : edges]
each_divModInt8 = [case divModInt8# x y of (# q, r #) -> 1000 * fromEnum (I8# q) + fromEnum (I8# r) | (I8# x, I8# y) <- (minBound, -1) : edges]
each_divInt16 = [fromEnum (I16# (divInt16# x y)) | (I16# x, I16# y) <- edges]
each_modInt16 = [fromEnum (I16# (modInt16# x y)) | (I16# x, I16# y) <- edges]
each_divModInt16 = [case divModInt16# x y of (# q, r #) -> 100000 * fromEnum (I16# q) + fromEnum (I16# r) | (I16# x, I16# y) <- edges]
each_divInt32 = [fromEnum (I32# (divInt32# x y)) | (I32# x, I32# y) <- edges]
each_modInt32 = [fromEnum (I32# (modInt32# x y)) | (I32# x, I32# y) <- edges]
each_divModInt32 = [case divModInt32# x y of (# q, r #) -> 3 * fromEnum (I32# q) + fromEnum (I32# r) | (I32# x, I32# y) <- edges]

edges :: (Bounded a, Integral a) => [(a, a)]
edges = [(x, y) | x <- xs, y <- xs, y /= 0, y /= -1 || x /= minBound] where xs = [0, 1, -1, 2, -2, 7, -7, 8, maxBound, maxBound - 1, minBound, minBound + 1]

-- | Where the processor stops GHC's program: at a division by 0, and of the
-- least number by -1 except at 8 bits. A division by 0 is here for 8 bits
-- too.
none_byZero, none_byZeroN, none_divInt, none_divInt8, none_divInt16, none_divInt32 :: [Int]
none_byZero = concat [[short (integerRem x 0), short (integerMod x 0)] | x <- [5, 0, -1, 2 ^ (70 :: Int)]]
none_byZeroN = concat [[shortN (naturalQuot x 0), shortN (naturalRem x 0), shortN (fst (naturalQuotRem x 0)), shortN (snd (naturalQuotRem x 0))] | x <- [5, 0, 2 ^ (70 :: Int)]]
none_divInt = concat [[I# (divInt# x y), I# (modInt# x y), case divModInt# x y of (# q, _ #) -> I# q, case divModInt# x y of (# _, r #) -> I# r] | (I# x, I# y) <- (minBound, -1) : [(x, 0) | x <- [5, 0, -1, minBound]]]
none_divInt8 = concat [[fromEnum (I8# (divInt8# x y)), fromEnum (I8# (modInt8# x y)), case divModInt8# x y of (# q, _ #) -> fromEnum (I8# q), case divModInt8# x y of (# _, r #) -> fromEnum (I8# r)] | (I8# x, I8# y) <- [(x, 0) | x <- [5, 0, -1, minBound]]]
none_divInt16 = concat [[fromEnum (I16# (divInt16# x y)), fromEnum (I16# (modInt16# x y)), case divModInt16# x y of (# q, _ #) -> fromEnum (I16# q), case divModInt16# x y of (# _, r #) -> fromEnum (I16# r)] | (I16# x, I16# y) <- (minBound, -1) : [(x, 0) | x <- [5, 0, -1, minBound]]]
none_divInt32 = concat [[fromEnum (I32# (divInt32# x y)), fromEnum (I32# (modInt32# x y)), case divModInt32# x y of (# q, _ #) -> fromEnum (I32# q), case divModInt32# x y of (# _, r #) -> fromEnum (I32# r)] | (I32# x, I32# y) <- (minBound, -1) : [(x, 0) | x <- [5, 0, -1, minBound]]]

-- | Every pair at 8 bits: for each divisor one number, computed from the
-- quotients, the remainders and both together for all 256 dividends.
t_low8, t_below8, t_above8, t_high8 :: [Int]
t_low8 = [I# (all8 -128# y 0#) | I# y <- [-128 .. -65]]
t_below8 = [I# (all8 -128# y 0#) | I# y <- [-64 .. -1]]
t_above8 = [I# (all8 -128# y 0#) | I# y <- [1 .. 64]]
t_high8 = [I# (all8 -128# y 0#) | I# y <- [65 .. 127]]

all8 :: Int# -> Int# -> Int# -> Int#
all8 128# _ n = n
all8 x y n = case intToInt8# y of
  c -> case intToInt8# x of
    a -> case divModInt8# a c of
      (# q, r #) -> all8 (x +# 1#) y (((((((n *# 31#) +# int8ToInt# (divInt8# a c)) *# 257#) +# int8ToInt# (modInt8# a c)) *# 257#) +# int8ToInt# q) *# 257# +# int8ToInt# r)

-- | A division of an argument that has no value. The arguments are unlifted,
-- so the call evaluates them; the printer determines which one is evaluated
-- first.
each_noValue :: [Int]
each_noValue = [fromEnum (I8# (divInt8# (case undefined of I8# x -> x) (intToInt8# 3#))), fromEnum (I8# (modInt8# (intToInt8# 3#) (case undefined of I8# x -> x))),
  fromEnum (I32# (divInt32# (case undefined of I32# x -> x) (intToInt32# 3#))), fromEnum (I32# (modInt32# (intToInt32# 3#) (case undefined of I32# x -> x)))]

-- | Shifts of the library, by less than the width, by the width and by more,
-- also for Int8, whose functions have no cut.
each_shifts8, each_shifts32, each_shifts64, each_shiftsWord, each_shiftsInt, each_shiftsInt8, each_shiftsInt64 :: [Int]
each_shifts8 = shifts fromIntegral (map fromIntegral shifted :: [Word8])
each_shifts32 = shifts fromIntegral (map fromIntegral shifted :: [Word32])
each_shifts64 = shifts fromIntegral (map fromIntegral shifted :: [Word64])
each_shiftsWord = shifts fromIntegral (map fromIntegral shifted :: [Word])
each_shiftsInt = shifts id shifted
each_shiftsInt8 = shifts fromIntegral (map fromIntegral shifted :: [Int8])
each_shiftsInt64 = shifts fromIntegral (map fromIntegral shifted :: [Int64])
shifted :: [Int]
shifted = [0, 1, 5, 128, 255, -1, -40000, 81985529216486895, maxBound, minBound]
shifts :: Bits a => (a -> Int) -> [a] -> [Int]
shifts f xs = [ f (g x i) | x <- xs, i <- [0, 1, 7, 8, 9, 31, 32, 63, 64, 65, 200, maxBound], g <- [shiftL, shiftR] ] ++ [ f (rotateL x i) | x <- xs, i <- [0, 1, 7, 8, 13, 63, 64, 65] ]

-- | The logical shifts to the right, which no method uses: at each distance up
-- to 70, at the greatest one, and of a number that has no value.
each_iShiftRL, each_shiftRLInt8, each_shiftRLInt16, each_shiftRLInt32 :: [Int]
each_iShiftRL = [I# (iShiftRL# x i) | I# x <- moved, I# i <- maxBound : [0 .. 70]] ++ [I# (iShiftRL# (case undefined of I# x -> x) 64#)]
each_shiftRLInt8 = [fromEnum (I8# (shiftRLInt8# (intToInt8# x) i)) | I# x <- moved, I# i <- maxBound : [0 .. 70]] ++ [fromEnum (I8# (shiftRLInt8# (case undefined of I8# x -> x) 8#))]
each_shiftRLInt16 = [fromEnum (I16# (shiftRLInt16# (intToInt16# x) i)) | I# x <- moved, I# i <- maxBound : [0 .. 70]] ++ [fromEnum (I16# (shiftRLInt16# (case undefined of I16# x -> x) 16#))]
each_shiftRLInt32 = [fromEnum (I32# (shiftRLInt32# (intToInt32# x) i)) | I# x <- moved, I# i <- maxBound : [0 .. 70]] ++ [fromEnum (I32# (shiftRLInt32# (case undefined of I32# x -> x) 32#))]
moved :: [Int]
moved = [-1, 1, 81985529216486895, -9223372034707259264]

-- | Shifts by a negative distance, for which GHC leaves the result
-- undefined. The other three of `cuts.core` are not exported to a test; the
-- methods that use them require a distance of at least 0.
none_shift, none_shiftRL :: [Int]
none_shift = concat [[I# (iShiftL# x i), I# (word2Int# (shiftL# (int2Word# x) i)), I# (word2Int# (shiftRL# (int2Word# x) i))] | I# x <- [-1, 1], I# i <- [-1, -8, -64, minBound]]
none_shiftRL = concat [[I# (iShiftRL# x i), fromEnum (I8# (shiftRLInt8# (intToInt8# x) i)), fromEnum (I16# (shiftRLInt16# (intToInt16# x) i)), fromEnum (I32# (shiftRLInt32# (intToInt32# x) i))] | I# x <- [-1, 1], I# i <- [-1, -8, -64, minBound]]
