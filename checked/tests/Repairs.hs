{-# LANGUAGE MagicHash #-}
module Repairs where
import Data.Char (ord, chr, isDigit)
import Data.Ratio (numerator, denominator, (%))
import Control.Exception (Exception (..))
import GHC.Num.Integer (Integer (..))
import GHC.Num.Natural (Natural (..))
import GHC.Exts (Int (..), Word (..), isTrue#, (>#))

-- what the linker has to refuse, and with which messages: test.py reads these
-- lines
-- refused t_displayed: no form for the foreign call
b :: Bool -> Int
b x = if x then 1 else 0
-- 1. type representations
-- the dictionary of `Exception` contains the representation of the type;
-- functions that inspect one need MD5, which GHC implements in C
data Broken = Broken Int deriving Show
instance Exception Broken
t_displayed :: [Int]
t_displayed = [length (displayException (Broken 7)), length (show (toException (Broken 7)))]
-- 2. the constructors of numbers
kind :: Integer -> Int
kind n = case n of { IS x -> 100 + I# x; IP _ -> 1; IN _ -> 2 }
small :: Integer -> Int
small (IS x) | isTrue# (x ># 5#) = 1
small _ = 0
natural :: Natural -> Int
natural n = case n of { NS w -> fromEnum (W# w); NB _ -> -1 }
remade :: Integer -> Integer
remade n = case n of { IS x -> IS x; IP x -> IP x; IN x -> IN x }
edges :: [Integer]
edges = [0, 1, -1, 2 ^ (63 :: Int) - 1, 2 ^ (63 :: Int), -2 ^ (63 :: Int), -2 ^ (63 :: Int) - 1, 10 ^ (30 :: Int), -10 ^ (30 :: Int)]
t_kind, t_small, t_natural, t_remade, each_under :: [Int]
t_kind = map kind edges
t_small = map small (6 : edges)
t_natural = map natural [0, 5, 2 ^ (63 :: Int) - 1, 2 ^ (64 :: Int), 10 ^ (30 :: Int)]
t_remade = map (\n -> b (remade n == n)) edges
each_under = [kind (toInteger (minBound :: Int) - 1), kind undefined]
-- a constructor given a number that GHC's library never gives it: the result is
-- not a valid `Integer` or `Natural`, and GHC's comparison gives `False` for it
-- where the numbers are equal
flipped :: Integer -> Integer
flipped n = case n of { IP x -> IN x; IN x -> IP x; IS _ -> negate n }
size :: Integer -> Natural
size n = case n of { IP x -> NB x; IN x -> NB x; IS _ -> fromInteger (abs n) }
t_rebuilt, none_rebuilt :: [Int]
t_rebuilt = map (\n -> b (flipped n == negate n)) (filter (/= 2 ^ (63 :: Int)) edges ++ [2 ^ (63 :: Int) + 1]) ++ map (\n -> b (size n == fromInteger (abs n))) [5, 2 ^ (64 :: Int), -2 ^ (64 :: Int), 10 ^ (30 :: Int)]
none_rebuilt = kind (flipped (2 ^ (63 :: Int))) : map (\n -> b (size n == fromInteger (abs n))) [2 ^ (63 :: Int), -2 ^ (63 :: Int) - 1, 2 ^ (64 :: Int) - 1, 1 - 2 ^ (64 :: Int)]
-- 3. strict fields
data S a = S !a a | L a !a !Int
first, second :: S Int -> Int
first s = case s of { S x _ -> x; L x _ _ -> x }
second s = case s of { S _ y -> y; L _ y _ -> y }
t_strict, t_lazy, t_strictBad, t_strictBad2, t_partial, t_order, t_ratio, t_ratioBad :: [Int]
t_strict = [first (S 1 2), second (S 1 2), first (L 1 2 3), second (L 1 2 3)]
t_lazy = [first (S 1 undefined), second (L undefined 2 3)]
t_strictBad = [second (S undefined 2)]
t_strictBad2 = [L 1 2 undefined `seq` 1]
t_partial = [S (undefined :: Int) `seq` 1, L (1 :: Int) undefined `seq` 2]
t_order = map (second . S 1) [4, 5]
t_ratio = [fromInteger (numerator r), fromInteger (denominator r)] where r = (6 % 4) + (-1 % 3) :: Rational
t_ratioBad = [fromInteger (numerator (1 % 0 :: Rational))]
-- 4. characters and strings
classes :: Char -> Int
classes c = case c of { 'a' -> 1; '\1234' -> 2; '\n' -> 3; _ | isDigit c -> 4 | otherwise -> 5 }
t_chars, t_strings, t_match, t_words, t_read, t_chrBad :: [Int]
t_chars = map classes "a\1234\n7z" ++ [ord 'x', ord (chr 955), b ('a' < 'b'), b (maxBound == '\1114111')]
t_strings = map ord ("na\239ve \955\&" ++ show "q\"\t") ++ [length "\0ab"]
t_match = [case "let" of { "in" -> 1; "let" -> 2; _ -> 3 }]
t_words = map length (words " a bc  def ") ++ map length (lines "x\n\nyz")
t_read = [foldl (\n c -> 10 * n + ord c - ord '0') 0 "4096"]
t_chrBad = [ord (chr (-1))]
