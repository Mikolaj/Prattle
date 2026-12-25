{-# LANGUAGE ForeignFunctionInterface, MagicHash, UnboxedSums, UnboxedTuples #-}
-- | Tests for the planted faults that no other test noticed (`loop/faults.py`),
-- and for the cases that `loop/reach.py` found untested.
module Reached where

import GHC.Exts (Word (..), seq, unpackCString#)
import GHC.Num.Natural (Natural, naturalToWordMaybe#)

data Colour = Red | Green | Blue deriving (Bounded, Enum, Eq, Ord)

-- | The numbers of the constructors: a comparison of two of them stays right if
-- all are off by one.
each_tags, each_back :: [Int]
each_tags = map fromEnum [Red, Green, Blue] ++ map fromEnum [False, True] ++ [fromEnum (succ Red), fromEnum (maxBound :: Colour)]
each_back = [case toEnum i of { Red -> 5; Green -> 6; Blue -> 7 } | i <- [0, 1, 2, 3, -1]]

-- | Refused with a message: a call of C, and a literal in memory with a byte 0,
-- where GHC's string ends and the machine's would not.
foreign import ccall unsafe "stdlib.h labs" distance :: Int -> Int

t_foreign, t_zeroByte :: [Int]
t_foreign = [distance (-5)]
t_zeroByte = map fromEnum (unpackCString# "a\0b"#)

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
