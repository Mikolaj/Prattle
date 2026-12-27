{-# LANGUAGE CPP, ForeignFunctionInterface, MagicHash, UnboxedSums, UnboxedTuples #-}
-- | Tests for the planted faults that no other test noticed (`loop/faults.py`),
-- and for the cases that `loop/reach.py` found untested.
module Reached where

import GHC.Base (eqString)
import GHC.Exts (Word (..), seq, unpackAppendCString#, unpackCString#, unpackCStringUtf8#)
import GHC.Num.Natural (Natural, naturalToWordMaybe#)
#if __GLASGOW_HASKELL__ >= 914
import GHC.Internal.CString (unpackAppendCStringUtf8#)
#else
import GHC.CString (unpackAppendCStringUtf8#)

-- what the linker has to refuse, and with which messages: test.py reads these
-- lines
-- refused t_foreign: realWorld#: a primitive operation without a meaning
-- refused t_halves t_overlong t_tooGreat t_zeroByte t_zeroCompared t_zeroJoined t_zeroNamed: no form for the literal with a byte 0 or no right UTF-8
-- refused t_tooGreatHere: no form for the literal '\\2097151'#
#endif

data Colour = Red | Green | Blue deriving (Bounded, Enum, Eq, Ord)

-- | The numbers of the constructors: a comparison of two of them stays right if
-- all are off by one.
each_tags, each_back :: [Int]
each_tags = map fromEnum [Red, Green, Blue] ++ map fromEnum [False, True] ++ [fromEnum (succ Red), fromEnum (maxBound :: Colour)]
each_back = [case toEnum i of { Red -> 5; Green -> 6; Blue -> 7 } | i <- [0, 1, 2, 3, -1]]

-- | Refused with a message: a call of C, and a literal in memory with a 0
-- byte, or with bytes that are not valid UTF-8, that is passed to a function
-- for strings. GHC's rules join and compare all bytes, also at -O0, where
-- the function itself stops at the 0, and decodes two halves of a character
-- separately.
foreign import ccall unsafe "stdlib.h labs" distance :: Int -> Int

t_foreign, t_zeroByte, t_zeroJoined, t_zeroNamed, t_zeroCompared, t_halves, t_overlong, t_tooGreat, t_tooGreatHere :: [Int]
t_foreign = [distance (-5)]
t_zeroByte = map fromEnum (unpackCString# "a\0b"#)
t_zeroJoined = map fromEnum (unpackAppendCString# "a\0b"# (unpackCString# "c"#))
t_zeroNamed = map fromEnum (let a = "a\0b"# in unpackAppendCString# a (unpackCString# "c"#))
t_halves = map fromEnum (unpackAppendCStringUtf8# "\xC3"# (unpackCStringUtf8# "\xA9"#))
t_overlong = [fromEnum (eqString (unpackCStringUtf8# "\xC1\x81"#) (unpackCStringUtf8# "A"#))]
-- 0x1FFFFF is not a character: with -O, GHC assumes that it knows the result of
-- a comparison with `maxBound`. In the second test GHC has decoded the literal
-- itself.
t_tooGreat = map fromEnum (unpackCStringUtf8# "\xF7\xBF\xBF\xBF"#)
t_tooGreatHere = [fromEnum (case unpackCStringUtf8# "\xF7\xBF\xBF\xBF"# of { c : _ -> c > maxBound; _ -> False })]
t_zeroCompared = [fromEnum (eqString (unpackCString# "a\0b"#) (unpackCString# "a\0c"#))]

-- | The number from which on a `Natural` does not fit into a word: a library
-- function that is not a cut matches on its constructors.
each_fitsWord :: [Int]
each_fitsWord = [case naturalToWordMaybe# n of { (# | w #) -> fromEnum (W# w `quot` 7); (# _ | #) -> -1 } | n <- [0, 5, 18446744073709551614, 18446744073709551615, 18446744073709551616, 18446744073709551617]]

-- | `seq` as an argument of a function: where it has both arguments, GHC
-- compiles it to a `case`. The last two show which argument is evaluated
-- first.
each_seq :: [Int]
each_seq = [given seq undefined 1, given seq 1 2, given seq 1 undefined, given seq undefined endless, given seq endless undefined]
 where endless = up 0 where up n = if n < (0 :: Int) then n else up (if n > 5 then 0 else n + 1)

given :: (Int -> Int -> Int) -> Int -> Int -> Int
given f x y = f x y
