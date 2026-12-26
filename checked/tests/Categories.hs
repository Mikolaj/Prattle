-- | GHC's Unicode table, read from its literals by the operations that
-- `Addresses.hs` tests, and the functions that use it. Here only some of the
-- characters are tested; `checked/characters.py` runs over all of them. One
-- number stands for the categories of 64 characters.
module Categories where

import Data.Char
import Data.List (foldl')
import Text.Read (readMaybe)

hashed :: (Char -> Int) -> [Int] -> Int
hashed f = foldl' (\n c -> n * 31 + f (chr c)) 7

t_first, t_second, t_scripts, t_later, t_last, t_upperCase, t_lowerCase :: [Int]
t_first = [hashed (fromEnum . generalCategory) [c .. c + 63] | c <- [0, 64 .. 960]]
t_second = [hashed (fromEnum . generalCategory) [c .. c + 63] | c <- [1024, 1088 .. 8128]]
t_scripts = [hashed (fromEnum . generalCategory) [c .. c + 63] | c <- [8192, 8256 .. 13248]]
t_later = [hashed (fromEnum . generalCategory) [c, c + 97 .. c + 97 * 63] | c <- [13312, 13312 + 97 * 64 .. 1100000]]
t_last = [hashed (fromEnum . generalCategory) [c .. c + 63] | c <- [55168, 55232, 57280, 63680, 64960, 65472, 917504, 983040 - 64, 983040, 1048576 - 64, 1048576, 1114112 - 64]]
t_upperCase = [hashed (fromEnum . isUpperCase) [c .. c + 63] | c <- [0, 64 .. 1216] ++ [127232, 127296, 127424, 1114048]]
t_lowerCase = [hashed (fromEnum . isLowerCase) [c .. c + 63] | c <- [0, 64 .. 1216] ++ [125120, 125184, 125312, 1114048]]

-- | The categories of the 64 characters starting at 64 * k.
block :: Int -> Int
block k = hashed (fromEnum . generalCategory) [64 * k .. 64 * k + 63]

-- | The characters at which two people expected a table to be wrong: an edge of
-- a block, a gap, a surrogate, a code that is not a character, two categories
-- that are easily confused.
named :: [Char]
named = "\0 ()$+aZ09_\x85\xAA\xAD\x138\x139\x1C5\x300\x378\x903\x1C89\x2028\x20C1\x3000\x3042\x4E01\xAC01\xD7A3\xD7A4\xD800\xDFFF\xE000\xFDD0\xFFFF\x323B0\xE0001\xE0100\xE01EF\xE01F0\xF0000\xF0001\xFFFFD\xFFFFE\xFFFFF\x10FFFD\x10FFFE\x10FFFF"

each_named, each_predicates, each_undefined, t_read, t_readBack, t_noRead :: [Int]
each_named = map (fromEnum . generalCategory) named
each_predicates = [foldl' (\n p -> 2 * n + fromEnum (p c)) 0 [isAlpha, isUpper, isLower, isAlphaNum, isPrint, isControl, isSpace, isPunctuation, isSymbol, isUpperCase, isLowerCase, isDigit] | c <- named]
each_undefined = [generalCategory undefined `seq` 1, fromEnum (generalCategory undefined), fromEnum (isAlpha undefined)]
-- without sharing a `read` takes about ten million steps, so it is compared
-- only with sharing
t_read = [read "123", read " ( -7)", fromEnum (readMaybe "12x" == (Nothing :: Maybe Int))]
t_readBack = [length (read "[1,2, 3]" :: [Int]), fst (read "(1,True)" :: (Int, Bool)), fromEnum (read "'\\955'" :: Char), length (read "\"a\\tb\"" :: String)]
t_noRead = [read "x"]
