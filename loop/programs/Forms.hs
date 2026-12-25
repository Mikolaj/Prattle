{-# LANGUAGE GHC2024, MagicHash, UnboxedTuples #-}
-- | Test programs for the loop: they have the forms of Core and the operations
-- that no other program of the standing test reaches (reach.py).
module Forms where

import Data.Char (chr, isAlpha, ord)
import Data.Coerce (coerce)
import Data.Int (Int16, Int32, Int64, Int8)
import Data.Word (Word16, Word32, Word64, Word8)
import GHC.Exts (Int (I#), Word (W#), addIntC#, addWordC#, plusWord2#, subIntC#, subWordC#, timesWord2#, isTrue#, (==#))
import Numeric.Natural (Natural)

-- The types are used only inside the functions, so that the kit needs no code
-- for them.

data Colour = Red | Green | Blue deriving (Eq, Ord, Enum)

colour :: Natural -> Colour
colour n = if n == 0 then Red else if n == 1 then Green else Blue

-- | The index of a constructor, `dataToTag#`, and the way back, `tagToEnum#`.
hue, shade :: Natural -> Natural -> Natural
hue a b = if colour a < colour b then 10 else if colour a == colour b then 20 else 30
shade a b = case toEnum (if a < b then 1 else 2) of Red -> 1; Green -> 2; Blue -> 3

-- | GHC throws where no alternative matches; `patError` is a function of this
-- module and has a value.
missing, spelled, patError :: Natural -> Natural
missing n = case colour n of Red -> 1; Green -> 2
spelled n = patError (n + 1)
patError n = n + 5

-- | Characters and strings: a literal with characters above 127, one without,
-- and patterns.
letter, plain, vowel, word, alphabetic :: Natural -> Natural
letter n = case "\233\8364" of c : d : _ -> code (if n == 0 then c else d); _ -> 7
plain n = case "az" of c : d : _ -> code (if n == 0 then c else d); _ -> 7
vowel n = case (if n == 0 then 'a' else if n == 1 then '\233' else 'z') of 'a' -> 1; '\233' -> 2; _ -> 3
word n = case (if n == 0 then "ab" else "a") of "ab" -> 1; _ -> 2
alphabetic n = if isAlpha (chr (if n == 0 then 65 else 48)) then 1 else 2

code :: Char -> Natural
code c = fromIntegral (ord c)

newtype Metres = Metres Natural
data Point = Point !Natural Natural
data Typed a where
  Number :: !Natural -> Typed Natural
  Truth :: Bool -> Typed Bool

-- | A newtype, a strict field that is evaluated and not used, and a strict
-- field of a constructor with a type equality.
metres, coerced, point, typed, evaluated :: Natural -> Natural -> Natural
metres a b = let Metres m = longer (Metres a) in m + b
 where longer (Metres x) = Metres (x + 1)
coerced a b = coerce (Metres a) + b
point a b = case Point (a - b) 1 of Point _ y -> y
typed a b = value (Number a) + (if holds (Truth (a < b)) then 1 else 2)
 where
  value :: Typed Natural -> Natural
  value (Number n) = n
  holds :: Typed Bool -> Bool
  holds (Truth t) = t
evaluated a b = (a - b) `seq` 1

-- | A class with one method, whose dictionary is that method, and one with a
-- superclass and two methods, whose dictionary is a constructor.
class Weight a where weight :: a -> Natural
class Weight a => Load a where
  load, twiceLoad :: a -> Natural
  twiceLoad x = load x + load x

instance Weight Bool where weight b = if b then 1 else 2
instance Load Bool where load b = weight b + 10

weighs :: Load a => a -> Natural
weighs x = weight x + twiceLoad x

loaded :: Bool -> Natural
loaded = weighs

-- | Negative literals, and literals beyond 64 bits.
negative, wide :: Integer -> Integer
negative a = if a == -3 then -18446744073709551617 else a - 5
wide a = if a < 36893488147419103232 then 1 else a
huge :: Natural -> Natural
huge a = if a < 36893488147419103232 then 1 else 2

-- | Operations on `Integer` and `Natural`.
signs, compared, tested, both, floored :: Integer -> Integer -> Integer
signs a b = signum a * 100 + abs b
compared a b = case compare a b of LT -> 10; EQ -> 20; GT -> 30
tested a b = (if a /= b then 1 else 2) + (if a > b then 10 else 20) + (if a >= b then 100 else 200)
both a b = if b == 0 then 7 else case quotRem a b of (q, r) -> q - 3 * r
floored a b = if b == 0 then 7 else case divMod a b of (q, r) -> q - 3 * r

parted, ordered, product2, signed :: Natural -> Natural -> Natural
parted a b = if b == 0 then 7 else case quotRem a b of (q, r) -> q + 3 * r
ordered a b = (if a /= b then 1 else 2) + (if a > b then 10 else 20) + (if a >= b then 100 else 200)
product2 a b = a * b + 1
signed a b = if b == 0 then negate b + 5 else signum a

-- | Operations on `Int`.
halves, floors, tests, negated :: Int -> Int -> Int
halves a b = if b == 0 then 7 else if b == -1 then 8 else case quotRem a b of (q, r) -> q - 3 * r + quot a b + rem a b
floors a b = if b == 0 then 7 else if b == -1 then 8 else case divMod a b of (q, r) -> q - 3 * r + div a b + mod a b
tests a b = (if a /= b then 1 else 2) + (if a > b then 10 else 20) + (if a >= b then 100 else 200) + (if a <= b then 1000 else 2000)
negated a b = if a < b then negate a else abs b + signum a

-- | The other widths, each through its class. The signed ones do without
-- `Integral`, since its instances use bit operations that have no row.
widthOf :: (Ord a, Num a) => a -> a -> Natural
widthOf x y = if x < y then 1 else if x > y then 2 else if x /= y then 3 else if x <= y then (if x >= y then (if x == y then 4 else 5) else 6) else 7

sumsOf :: (Ord a, Num a) => a -> a -> Natural
sumsOf x y = if x + y < x * y then 1 else if x - y == 1 then 2 else if negate x < y then 3 else 4

counted :: Integral a => a -> a -> Integer
counted x y = toInteger (x + y) + 2 * toInteger (x * y) + 3 * toInteger (x - y)

shared :: Integral a => a -> a -> Integer
shared x y = if y == 0 then 7 else toInteger (quot x y) + 2 * toInteger (rem x y) + (case quotRem x y of (q, r) -> 3 * toInteger q + 5 * toInteger r)

word8, word16, word32, word64, word0, int8, int16, int32, int64 :: Natural -> Natural -> Natural
word8 a b = widthOf (fromIntegral a :: Word8) (fromIntegral b)
word16 a b = widthOf (fromIntegral a :: Word16) (fromIntegral b)
word32 a b = widthOf (fromIntegral a :: Word32) (fromIntegral b)
word64 a b = widthOf (fromIntegral a :: Word64) (fromIntegral b)
word0 a b = widthOf (fromIntegral a :: Word) (fromIntegral b)
int8 a b = widthOf (fromInteger (toInteger a) :: Int8) (fromInteger (toInteger b))
int16 a b = widthOf (fromInteger (toInteger a) :: Int16) (fromInteger (toInteger b))
int32 a b = widthOf (fromInteger (toInteger a) :: Int32) (fromInteger (toInteger b))
int64 a b = widthOf (fromInteger (toInteger a) :: Int64) (fromInteger (toInteger b))

ints8, ints16, ints32, ints64 :: Natural -> Natural -> Natural
sums8, sums16, sums32, sums64, sums0 :: Natural -> Natural -> Integer
sums8 a b = counted (fromIntegral a :: Word8) (fromIntegral b)
sums16 a b = counted (fromIntegral a :: Word16) (fromIntegral b)
sums32 a b = counted (fromIntegral a :: Word32) (fromIntegral b)
sums64 a b = counted (fromIntegral a :: Word64) (fromIntegral b)
sums0 a b = counted (fromIntegral a :: Word) (fromIntegral b)
ints8 a b = sumsOf (fromInteger (toInteger a) :: Int8) (fromInteger (toInteger b))
ints16 a b = sumsOf (fromInteger (toInteger a) :: Int16) (fromInteger (toInteger b))
ints32 a b = sumsOf (fromInteger (toInteger a) :: Int32) (fromInteger (toInteger b))
ints64 a b = sumsOf (fromInteger (toInteger a) :: Int64) (fromInteger (toInteger b))

parts8, parts16, parts32, parts64, parts0, cuts8, cuts16, cuts32, cuts64 :: Natural -> Natural -> Integer
parts8 a b = shared (fromIntegral a :: Word8) (fromIntegral b)
parts16 a b = shared (fromIntegral a :: Word16) (fromIntegral b)
parts32 a b = shared (fromIntegral a :: Word32) (fromIntegral b)
parts64 a b = shared (fromIntegral a :: Word64) (fromIntegral b)
parts0 a b = shared (fromIntegral a :: Word) (fromIntegral b)
cuts8 a b = shared (fromIntegral a :: Int8) (fromIntegral (b `mod` 100))
cuts16 a b = shared (fromIntegral a :: Int16) (fromIntegral (b `mod` 100))
cuts32 a b = shared (fromIntegral a :: Int32) (fromIntegral (b `mod` 100))
cuts64 a b = shared (fromIntegral a :: Int64) (fromIntegral (b `mod` 100))

-- | Floor division at the widths below 64, with short clauses: of those of
-- `cuts8`, `cuts16` and `cuts32` AnTT shows only the beginning.
floored8, floored16, floored32, divided8, divided16, divided32 :: Natural -> Integer
floored8 a = toInteger (div (fromIntegral a :: Int8) 7) + 1000 * toInteger (mod (fromIntegral a :: Int8) (-7))
floored16 a = toInteger (div (fromIntegral a :: Int16) 7) + 100000 * toInteger (mod (fromIntegral a :: Int16) (-7))
floored32 a = toInteger (div (fromIntegral a :: Int32) 7) + 10000000000 * toInteger (mod (fromIntegral a :: Int32) (-7))
divided8 a = case divMod (fromIntegral a :: Int8) (-7) of (q, r) -> toInteger q + 1000 * toInteger r
divided16 a = case divMod (fromIntegral a :: Int16) (-7) of (q, r) -> toInteger q + 100000 * toInteger r
divided32 a = case divMod (fromIntegral a :: Int32) (-7) of (q, r) -> toInteger q + 10000000000 * toInteger r

-- | The operations with two results.
overflowed :: Int -> Int -> Int
overflowed (I# a) (I# b) = case addIntC# a b of
  (# s, c #) -> case subIntC# a b of (# d, e #) -> if isTrue# (c ==# 1#) then I# s else if isTrue# (e ==# 1#) then I# d else 7

carried, doubled :: Natural -> Natural -> Natural
carried a b = case (fromIntegral a, fromIntegral b) of
  (W# x, W# y) -> case addWordC# x y of
    (# s, c #) -> case subWordC# x y of (# d, e #) -> fromIntegral (W# s) + 3 * fromIntegral (W# d) + (if isTrue# (c ==# 0#) then 1 else 2) + (if isTrue# (e ==# 0#) then 10 else 20)
doubled a b = case (fromIntegral a, fromIntegral b) of
  (W# x, W# y) -> case plusWord2# x y of
    (# h, l #) -> case timesWord2# x y of (# i, m #) -> fromIntegral (W# h) + 3 * fromIntegral (W# l) + 5 * fromIntegral (W# i) + 7 * fromIntegral (W# m)
