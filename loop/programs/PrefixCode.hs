-- Copyright 2026 Anthropic PBC
-- SPDX-License-Identifier: Apache-2.0 AND Zlib
-- Changed for Prattle: `Code::set` of rattle/examples/zlib/common/src/code.rt
-- of Rattle and what it calls, rewritten in Haskell, with maps instead of
-- arrays; `codeOf` is new.
-- `reversedByte` and its table are from zlib/common/src/tables.rt, which is
-- close to zlib, (C) 1995-2026 Jean-loup Gailly and Mark Adler, under the
-- license in LICENSES/zlib.txt.

-- | A prefix code in canonical order (RFC 1951, 3.2.2), built from the length
-- of each symbol's code: how much of the code space each length uses,
-- the symbols in the order of their codes, and the codes with their bits
-- reversed, as they are read.
module PrefixCode where

import Assoc (Map)
import Assoc qualified as Map
import Data.Bits (shiftL, shiftR, (.&.), (.|.))

-- | A missing entry is 0.
type Array = Map Int

data Code = Code
  { codeLengths :: Array
  , symbolCount :: Int
  , spaceUsed :: Array
  , firstPlace :: Array
  , sortedSymbols :: Array
  , codeWords :: Array
  }

-- | The complete code space, in codes of 15 bits.
wholeSpace :: Int
wholeSpace = 1 `shiftL` 15

-- | The symbols are sorted only if the code space has room for them.
setLengths :: Array -> Code -> Code
setLengths lengths old
  | total > wholeSpace = measured
  | otherwise = sortSymbols lengths coded count next measured
  where
    size = length lengths
    (count, coded) = listCoded lengths
    tally = tallyLengths lengths coded count
    (total, next, measured) = measure (size - count) tally old
      { codeLengths = Map.union lengths (codeLengths old)
      , symbolCount = size
      , spaceUsed = Map.insert 0 0 (spaceUsed old)
      }

-- | The number of symbols that have a code, and these symbols.
listCoded :: Array -> (Int, Array)
listCoded lengths = go 0 0 []
  where
    go symbol count coded
      | symbol >= length lengths = (count, coded)
      | lengths `at` symbol /= 0 = go (symbol + 1) (count + 1) coded1
      | otherwise = go (symbol + 1) count coded1
      where
        coded1 = Map.insert count symbol coded

-- | The number of codes of each length.
tallyLengths :: Array -> Array -> Int -> Array
tallyLengths lengths coded count = go 0 []
  where
    go i tally
      | i >= count = tally
      | otherwise = go (i + 1) (Map.insert len (tally `at` len + 1) tally)
      where
        len = lengths `at` (coded `at` i)

-- | For each length, the space that the codes up to this length use, and the
-- place of its first symbol. The places are stored in the code, and also
-- returned as the next free places.
measure :: Int -> Array -> Code -> (Int, Array, Code)
measure = go 1 0
  where
    go len used first next code
      | len >= 16 = (used, next, code {firstPlace = Map.insert 16 first (firstPlace code)})
      | otherwise = go (len + 1) used1 (first + count) (Map.insert len first next) code
          { spaceUsed = Map.insert len used1 (spaceUsed code)
          , firstPlace = Map.insert len first (firstPlace code)
          }
      where
        count = next `at` len
        used1 = used + count `shiftL` (15 - len)

sortSymbols :: Array -> Array -> Int -> Array -> Code -> Code
sortSymbols lengths coded count = go 0
  where
    go i next code
      | i >= count = code
      | otherwise = go (i + 1) (Map.insert len (k + 1) next) code
          { sortedSymbols = Map.insert k symbol (sortedSymbols code)
          , codeWords = Map.insert k (reverse15 word) (codeWords code)
          }
      where
        symbol = coded `at` i
        len = lengths `at` symbol
        k = next `at` len
        rank = k - firstPlace code `at` len
        word = spaceUsed code `at` (len - 1) + rank `shiftL` (15 - len)

at :: Array -> Int -> Int
at array i = Map.findWithDefault 0 i array

-- | The code for a list of lengths, which are taken modulo 16.
codeOf :: [Int] -> Code
codeOf lengths = setLengths (zip [0 ..] (map (`mod` 16) lengths)) (Code [] 0 [] [] [] [])

reverse15 :: Int -> Int
reverse15 code =
  reversedByte (code .&. 255) `shiftL` 7 .|. reversedByte (code `shiftR` 8) `shiftR` 1

reversedByte :: Int -> Int
reversedByte byte = reversedBytes `at` byte

reversedBytes :: Array
reversedBytes = zip [0 ..]
  [ 0, 128, 64, 192, 32, 160, 96, 224, 16, 144, 80, 208, 48, 176, 112, 240, 8, 136, 72, 200, 40
  , 168, 104, 232, 24, 152, 88, 216, 56, 184, 120, 248, 4, 132, 68, 196, 36, 164, 100, 228, 20
  , 148, 84, 212, 52, 180, 116, 244, 12, 140, 76, 204, 44, 172, 108, 236, 28, 156, 92, 220, 60
  , 188, 124, 252, 2, 130, 66, 194, 34, 162, 98, 226, 18, 146, 82, 210, 50, 178, 114, 242, 10
  , 138, 74, 202, 42, 170, 106, 234, 26, 154, 90, 218, 58, 186, 122, 250, 6, 134, 70, 198, 38
  , 166, 102, 230, 22, 150, 86, 214, 54, 182, 118, 246, 14, 142, 78, 206, 46, 174, 110, 238, 30
  , 158, 94, 222, 62, 190, 126, 254, 1, 129, 65, 193, 33, 161, 97, 225, 17, 145, 81, 209, 49
  , 177, 113, 241, 9, 137, 73, 201, 41, 169, 105, 233, 25, 153, 89, 217, 57, 185, 121, 249, 5
  , 133, 69, 197, 37, 165, 101, 229, 21, 149, 85, 213, 53, 181, 117, 245, 13, 141, 77, 205, 45
  , 173, 109, 237, 29, 157, 93, 221, 61, 189, 125, 253, 3, 131, 67, 195, 35, 163, 99, 227, 19
  , 147, 83, 211, 51, 179, 115, 243, 11, 139, 75, 203, 43, 171, 107, 235, 27, 155, 91, 219, 59
  , 187, 123, 251, 7, 135, 71, 199, 39, 167, 103, 231, 23, 151, 87, 215, 55, 183, 119, 247, 15
  , 143, 79, 207, 47, 175, 111, 239, 31, 159, 95, 223, 63, 191, 127, 255
  ]
