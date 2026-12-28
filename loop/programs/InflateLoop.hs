-- Copyright 2026 Anthropic PBC
-- SPDX-License-Identifier: Apache-2.0 AND Zlib
-- Changed for Prattle: `fast` of rattle/examples/zlib/inflate/src/symbols.rt
-- of Rattle and what it calls there, in table.rt, in zlib/common and in
-- zlib/bytes, rewritten in Haskell. The changes are that the window is a list
-- that is passed on, that a distance below 1 is tested for, and that `decoded`
-- with its tables is new.
-- `Bits`, `refill` and `skip` are from zlib/common/src/bits.rt, which is nearly
-- code of fdeflate, by the image-rs Developers, MIT or Apache-2.0,
-- and close to zlib-rs, (C) 2024 Trifecta Tech Foundation, under the license in
-- LICENSES/zlib-rs.txt.
-- `slack`, `copyMatch`, `copyPeriodic` and the copy in `write` are from
-- zlib/common/src/output.rt, which is close to zlib-ng, (C) 1995-2024 Jean-loup
-- Gailly and Mark Adler, under
-- the license in LICENSES/zlib-ng.txt.

-- | The fast loop of a decoder for deflate: while there is enough input and
-- enough room for the output, it looks up the next bits in a table and writes
-- literals or copies what was written before, 32 bytes at a time, possibly
-- past the end. The tables contain everything that it needs to know about the
-- code.
module InflateLoop where

import Data.Bits (shiftL, shiftR, xor, (.&.), (.|.))
import Data.Word (Word64, Word8)

type Bytes = [Word8]

-- | The bits that are loaded, how many of them are valid, and the next byte to
-- load.
data Bits = Bits
  { buffer :: Word64
  , available :: Int
  , nextByte :: Int
  }

-- | An entry of a table: literals and a copy, or a number, which is a base and
-- some extra bits.
data Step = Step
  { literalsOrMask :: Word64
  , base :: Int
  , extraShift :: Int
  , literalCount :: Int
  , copyLength :: Int
  }

-- | The entries for the next bits, and how many bits each of them uses.
data Table = Table
  { indexBits :: Int
  , steps :: Int -> Step
  , totals :: Int -> Int
  }

data Place = Place
  { bits :: Bits
  , index :: Int
  , total :: Int
  , end :: Int
  }

-- | Added to the total of an entry that gives a number. If the total is exactly
-- this, the table has no entry.
numberFlag :: Int
numberFlag = 128

-- | A match has at most 258 bytes, and a copy may write up to 64 more.
slack :: Int
slack = 258 + 64

decodeFast :: Table -> Table -> Bytes -> Bits -> Bytes -> Int -> Maybe (Bits, Int, Bytes)
decodeFast mainTable distanceTable input startBits startWindow startEnd =
  go (place mainTable startBits startEnd) startWindow
  where
    lastLoad = length input - 8
    lastEnd = length startWindow - slack
    go p window
      | nextByte (bits p) > lastLoad || end p > lastEnd = finish p window
      | otherwise = turn p {bits = refill input (bits p)} window
    turn p window
      | total p < numberFlag = do
          (p1, window1) <- whole mainTable p window
          if total p1 < numberFlag
            then whole mainTable p1 window1 >>= uncurry go
            else go p1 window1
      | total p == numberFlag || total q == numberFlag = finish p window
      | otherwise = split mainTable distanceTable p q window >>= uncurry go
      where
        q = place distanceTable (skip (total p - numberFlag) (bits p)) (end p)
    finish p window = Just (bits p, end p, window)

place :: Table -> Bits -> Int -> Place
place table from to =
  Place {bits = from, index = i, total = totals table i, end = to}
  where
    i = fromIntegral (buffer from .&. (1 `shiftL` indexBits table - 1))

-- | A step with literals or a short copy or both.
whole :: Table -> Place -> Bytes -> Maybe (Place, Bytes)
whole mainTable p window
  | distance > end p = Nothing
  | otherwise = Just (place mainTable after to, write step distance (end p) window)
  where
    step = steps mainTable (index p)
    distance = number step (buffer (bits p))
    after = skip (total p) (bits p)
    to = end p + literalCount step + copyLength step

-- | A copy whose length is given at one place and whose distance is given at
-- the other.
split :: Table -> Table -> Place -> Place -> Bytes -> Maybe (Place, Bytes)
split mainTable distanceTable p q window
  | distance > end p = Nothing
  | otherwise = Just (place mainTable after (end p + len), copyMatch len distance (end p) window)
  where
    len = number (steps mainTable (index p)) (buffer (bits p))
    distance = number (steps distanceTable (index q)) (buffer (bits q))
    after = skip (total p + total q - 2 * numberFlag) (bits p)

number :: Step -> Word64 -> Int
number step word =
  base step + fromIntegral (word `shiftR` extraShift step .&. literalsOrMask step)

-- | Afterwards at least 56 bits are valid.
refill :: Bytes -> Bits -> Bits
refill input from = Bits
  { buffer = buffer from .|. load64 (nextByte from) input `shiftL` available from
  , available = available from .|. 56
  , nextByte = nextByte from + (available from `xor` 63) `shiftR` 3
  }

skip :: Int -> Bits -> Bits
skip count from =
  from {buffer = buffer from `shiftR` count, available = available from - count}

write :: Step -> Int -> Int -> Bytes -> Bytes
write step distance start window =
  copy32 (to - distance) to (store16 start (literalsOrMask step) window)
  where
    to = start + literalCount step

copyMatch :: Int -> Int -> Int -> Bytes -> Bytes
copyMatch len distance start startWindow
  | distance < 32 = copyPeriodic len distance start startWindow
  | otherwise = go start startWindow
  where
    go to window
      | to + 64 >= start + len = window2
      | otherwise = go (to + 64) window2
      where
        window1 = copy32 (to - distance) to window
        window2 = copy32 (to + 32 - distance) (to + 32) window1

-- | The copy overlaps what it writes, so the same bytes are repeated. A
-- distance below 1, at which the loop would not advance, is in no table.
copyPeriodic :: Int -> Int -> Int -> Bytes -> Bytes
copyPeriodic len distance start startWindow
  | distance < 1 = startWindow
  | distance == 1 = paste start (replicate len (byteAt startWindow (start - 1))) startWindow
  | otherwise = go start distance startWindow
  where
    go to stride window
      | to >= start + len = window
      | stride <= 16 = go (to + stride) (stride + stride) window1
      | otherwise = go (to + stride) stride window1
      where
        window1 = copy32 (start - distance) to window

byteAt :: Bytes -> Int -> Word8
byteAt bytes i = if i < 0 then 0 else case drop i bytes of { byte : _ -> byte; [] -> 0 }

slice :: Int -> Int -> Bytes -> [Word8]
slice from count bytes = map (byteAt bytes) [from .. from + count - 1]

-- | Replaces old bytes by new ones.
paste :: Int -> [Word8] -> Bytes -> Bytes
paste to new old = take to old ++ new ++ drop (to + length new) old

copy32 :: Int -> Int -> Bytes -> Bytes
copy32 from to window = paste to (slice from 32 window) window

store16 :: Int -> Word64 -> Bytes -> Bytes
store16 to word = paste to [fromIntegral word, fromIntegral (word `shiftR` 8)]

load64 :: Int -> Bytes -> Word64
load64 from = foldr (\byte rest -> rest `shiftL` 8 .|. fromIntegral byte) 0 . slice from 8

-- | The loop with two small tables, after forty bytes of output. Sixteen zeros
-- follow the input, since the loop stops before the end. There is no value if
-- a copy goes back too far.
decoded :: [Word8] -> Maybe [Word8]
decoded bytes = case decodeFast smallMain smallDistances input (refill input (Bits 0 0 0)) window 40 of
  Nothing -> Nothing
  Just (_, to, written) -> Just (drop 40 (take to written))
  where
    input = bytes ++ replicate 16 0
    window = map fromIntegral [1 .. 40 :: Int] ++ replicate 400 0

-- | Indexed by two bits: one literal, two literals, a copy of 5 bytes from 5 or
-- 6 back, and a length from 3 to 34.
smallMain :: Table
smallMain = Table {indexBits = 2, steps = entry, totals = bitsOf}
  where
    entry i = case i of
      0 -> Step {literalsOrMask = 97, base = 0, extraShift = 63, literalCount = 1, copyLength = 0}
      1 -> Step {literalsOrMask = 98 + 256 * 99, base = 0, extraShift = 63, literalCount = 2, copyLength = 0}
      2 -> Step {literalsOrMask = 1, base = 5, extraShift = 2, literalCount = 0, copyLength = 5}
      _ -> Step {literalsOrMask = 31, base = 3, extraShift = 2, literalCount = 0, copyLength = 0}
    bitsOf i = case i of { 0 -> 2; 1 -> 2; 2 -> 3; _ -> numberFlag + 7 }

-- | Indexed by one bit: the distance 1, and a distance from 2 to 65.
smallDistances :: Table
smallDistances = Table {indexBits = 1, steps = entry, totals = bitsOf}
  where
    entry i = case i of
      0 -> Step {literalsOrMask = 0, base = 1, extraShift = 1, literalCount = 0, copyLength = 0}
      _ -> Step {literalsOrMask = 63, base = 2, extraShift = 1, literalCount = 0, copyLength = 0}
    bitsOf i = case i of { 0 -> numberFlag + 1; _ -> numberFlag + 7 }
