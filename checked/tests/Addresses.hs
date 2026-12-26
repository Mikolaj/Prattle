{-# LANGUAGE CPP, MagicHash #-}
-- | A literal in memory, @"..."#@, and what reads from it: the operations
-- with the schemes `byte`, `word` and `distance` in `primitives.rows`, and
-- GHC's functions that use them. A literal has a byte for each character,
-- including a 0, and GHC writes a 0 after the last one. Most of the inputs
-- were suggested by two people for the mistakes that they expected.
module Addresses where

import GHC.Exts
#if __GLASGOW_HASKELL__ >= 914
import GHC.Internal.CString (unpackNBytes#)
#else
import GHC.CString (unpackNBytes#)
#endif
import OfAddress

-- Not inlined: at -O1 GHC would combine the address of a literal and a huge
-- distance into one address, which the linker refuses.
{-# NOINLINE byte #-}
{-# NOINLINE char #-}
{-# NOINLINE word #-}
{-# NOINLINE on #-}
byte, char, word :: Addr# -> Int -> Int
byte a (I# i) = I# (word2Int# (word8ToWord# (indexWord8OffAddr# a i)))
char a (I# i) = I# (ord# (indexCharOffAddr# a i))
word a (I# i) = I# (word2Int# (indexWordOffAddr# a i))

on :: Addr# -> Int -> (Addr# -> r) -> r
on a (I# n) f = f (plusAddr# a n)

-- | From the first byte to the 0 after the last.
each_bytes, each_chars, each_end, each_escapes :: [Int]
each_bytes = map (byte "ab\0\128\255\&1"#) [0 .. 6] ++ map (byte "\0\0"#) [0 .. 2] ++ [byte ""# 0]
each_chars = map (char "ab\0\128\255\&1"#) [0 .. 6] ++ map (char "\xC3\xA9"#) [0 .. 2] ++ [char ""# 0]
each_end = [byte "abc"# 3, byte "abc\0"# 3, byte "abc\0"# 4, byte "\0abc"# 4]
each_escapes = [byte "\200"# 0, byte "\25"# 0, byte "\0\&1"# 1, byte "\SOH"# 0, byte "\1\&2"# 1, byte "\x80"# 0]

-- | Eight bytes at a time, the first one the least significant, also at an
-- offset that is not a multiple of 8, and including the 0 after the last
-- byte.
each_words, each_wordsBetween :: [Int]
each_words = map (word "abcdefghijklmnop"#) [0, 1] ++ map (word "\1\0\0\0\0\0\0\0\2\0\0\0\0\0\0\0"#) [0, 1] ++ [word "\255\255\255\255\255\255\255\255"# 0, word "\0\0\0\0\0\0\0\128"# 0, word "abcdefg"# 0]
each_wordsBetween = [on "abcdefghijklmnop"# n (\a -> word a 0) | n <- [0 .. 9]] ++ [on "\1\0\0\0\0\0\0\0\2\0\0\0\0\0\0\0"# 8 (\a -> word a (-1))]

-- | A word is unsigned, which its `Int#` does not show.
each_unsigned :: [Int]
each_unsigned = [fromEnum (W# (indexWordOffAddr# "\255\255\255\255\255\255\255\255"# 0#) > 5), fromEnum (W# (indexWordOffAddr# "\0\0\0\0\0\0\0\128"# 0#) `quot` 4294967296)]

-- | An address may leave its literal and come back.
each_moved :: [Int]
each_moved = [on "abc"# 2 (\a -> byte a (-1)), on "abc"# 2 (\a -> on a (-2) (\b -> byte b 0)), on "abc"# 100 (\a -> on a (-100) (\b -> byte b 0)), on "abc"# 10 (\a -> byte a (-9)), on "abc"# (-1) (\a -> byte a 1),
  on "abc"# maxBound (\a -> on a maxBound (\b -> byte b 3)), on "ab\0cd"# 3 (\a -> char a 0), on "abc"# undefined (\_ -> 5), byte "abc"# undefined]

-- | What GHC's functions make of a literal: up to the first 0 byte, decoded by
-- bytes or as UTF-8. The printer decodes the string literals of the source;
-- GHC's code decodes the others.
each_text, each_utf8, each_more :: [Int]
each_text = concat [code (text "abc"#), code (text "ab\0cd"#), code (text "\0"#), code (text ""#), code (text "\xC3\xA9"#), code (text "\xC0\x80"#),
  on "a\0b"# 2 (\a -> code (text a)), on "abc"# 3 (\a -> code (text a)), code "a\0b", code "\0", code "a\233\0\955\1114111z", code "\55296"]
each_utf8 = concat [code (textUtf8 "a\0b"#), code (textUtf8 "\xC3\xA9z"#), code (textUtf8 "\xC0\x80"#), code (textUtf8 "\xED\xA0\x80"#), on "a\xC3\xA9z"# 1 (\a -> code (textUtf8 a)),
  on "\xF4\x8F\xBF\xBF\xE2\x82\xAC"# 0 (\a -> code (textUtf8 a))]
each_more = concat [code (before "ab"# "c"), code (beforeUtf8 "\xC3\xA9"# "c"), folded "ab\0c"# (\c r -> fromEnum c : r) [7], foldedUtf8 "\xC3\xA9"# (\c r -> fromEnum c : r) [7],
  code (unpackNBytes# "a\0b\200"# 4#)]

-- | The length comes first, so that a string that ends too early or too late is
-- noticed, whatever comes next to it.
code :: String -> [Int]
code s = length s : map fromEnum s

-- | Before the first byte, and after the 0 at the end, GHC reads whatever is
-- in memory; a word is there only if all its bytes are. A run that built a
-- number with so many digits would not finish.
none_reads, none_words :: [Int]
none_reads = [byte "abc"# (-1), byte "abc"# 4, byte "abc"# 4611686018427387904, byte "abc"# minBound, byte "abc"# maxBound, char "abc"# (-1), char "abc"# 4, char "\0"# 2, on "abc"# 4 (\a -> byte a 0), on "abc"# (-1) (\a -> byte a 0),
  on "abc"# 4 (\a -> length (text a)), byte ""# 1]
none_words = [word "abc"# 0, word "abcdef"# 0, word "abcdefgh"# 1, word "abcdefgh"# (-1), on "abcdefgh"# 2 (\a -> word a 0), on "abcdefgh"# (-1) (\a -> word a 0), word "abcdefgh"# 1152921504606846976, word "\1\0\0\0\0\0\0\0"# 1]
