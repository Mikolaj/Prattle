{-# LANGUAGE MagicHash #-}
-- | A `case` on a literal at each type that has literals: at the literals, next
-- to them and at the ends of the range. The scrutinee may have no value. The
-- linker refuses a negative pattern at `Int`, so nothing is compared there.
-- `loop/programs/Literals.hs`, a test of the loop, has the clause that AnTT
-- computes for the same functions on an unknown number.
module Literals where

import Data.Int (Int16, Int8)
import Data.Word (Word16, Word8)
import GHC.Exts (Char (..), Int (..), Word (..))
import Numeric.Natural (Natural)

-- what the linker has to refuse, and with which messages: test.py reads these
-- lines
-- refused each_negative: no form for the pattern -9223372036854775808#

each_int, each_word, each_word8, each_int8, each_word16, each_int16, each_natural, each_integer, each_char, each_string, each_bare, each_nested, each_guarded, each_negative :: [Int]
each_int = map f [0, 1, 7, 2, maxBound, maxBound - 1, minBound, -1, undefined]
 where f :: Int -> Int
       f = \case { 7 -> 1; 0 -> 2; 9223372036854775807 -> 3; 1 -> 4; _ -> 5 }
each_word = map f [0, 1, 7, 18446744073709551615, 9223372036854775808, 9223372036854775807, undefined]
 where f :: Word -> Int
       f = \case { 7 -> 1; 0 -> 2; 18446744073709551615 -> 3; 9223372036854775808 -> 4; _ -> 5 }
each_word8 = map f [0, 1, 7, 255, 254, undefined]
 where f :: Word8 -> Int
       f = \case { 7 -> 1; 0 -> 2; 255 -> 3; _ -> 5 }
each_int8 = map f [0, 1, 7, 127, -128, -1, undefined]
 where f :: Int8 -> Int
       f = \case { 7 -> 1; 0 -> 2; 127 -> 3; -128 -> 4; -1 -> 6; _ -> 5 }
each_word16 = map f [0, 7, 65535, 65534, undefined]
 where f :: Word16 -> Int
       f = \case { 7 -> 1; 0 -> 2; 65535 -> 3; _ -> 5 }
each_int16 = map f [0, 7, 32767, -32768, -1, undefined]
 where f :: Int16 -> Int
       f = \case { 7 -> 1; 0 -> 2; 32767 -> 3; -32768 -> 4; _ -> 5 }
each_natural = map f [0, 1, 7, 18446744073709551615, 18446744073709551616, 18446744073709551617, 36893488147419103232, undefined]
 where f :: Natural -> Int
       f = \case { 7 -> 1; 0 -> 2; 18446744073709551615 -> 3; 18446744073709551616 -> 4; 36893488147419103232 -> 6; _ -> 5 }
each_integer = map f [0, 1, 7, -7, 9223372036854775807, 9223372036854775808, -9223372036854775808, -9223372036854775809, 18446744073709551616, undefined]
 where f :: Integer -> Int
       f = \case { 7 -> 1; 0 -> 2; 9223372036854775807 -> 3; 9223372036854775808 -> 4; -9223372036854775808 -> 6; -9223372036854775809 -> 8; -7 -> 9; _ -> 5 }
each_char = map f ['a', '\0', '\233', '\8364', '\1114111', 'b', undefined]
 where f :: Char -> Int
       f = \case { 'a' -> 1; '\0' -> 2; '\233' -> 3; '\8364' -> 4; '\1114111' -> 6; _ -> 5 }
each_string = map f ["", "a", "ab", "abc", "\233", "a" ++ undefined, undefined]
 where f :: String -> Int
       f = \case { "" -> 1; "ab" -> 2; "\233" -> 3; "abc" -> 4; _ -> 5 }
-- at the unlifted types, where the literal is in the Core as it is written
each_bare = [f 7, f 0, f 1, g 'a', g 'b', h 7, h 18446744073709551615, h 1]
 where f (I# n) = case n of { 7# -> 1; 0# -> 2; _ -> 5 } :: Int
       g (C# c) = case c of { 'a'# -> 1; _ -> 5 } :: Int
       h (W# w) = case w of { 7## -> 1; 18446744073709551615## -> 3; _ -> 5 } :: Int
-- two literals in one pattern: the first column decides whether the second is
-- evaluated
each_nested = [f x y | x <- [0, 1, 2], y <- [0, 5, undefined]] ++ [f undefined 0]
 where f :: Int -> Natural -> Int
       f 0 5 = 1; f 1 _ = 2; f 0 0 = 3; f _ 5 = 4; f _ _ = 6
each_guarded = map f [0, 1, 2]
 where f :: Int -> Int
       f 0 | False = 1; f 1 | True = 2; f 0 = 3; f _ = 4
each_negative = map f [-3, 3, -9223372036854775808, 0, undefined]
 where f :: Int -> Int
       f = \case { -3 -> 1; -9223372036854775808 -> 2; _ -> 5 }
