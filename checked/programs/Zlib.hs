-- | A prototype of a decoder for the zlib format (RFC 1950 and RFC 1951). It
-- is written for clarity, and is total: it terminates on every input, and
-- reports a wrong input as wrong.
--
-- Adapted from the specification in rattle/examples/zlib/format/specs of
-- Rattle, Copyright 2026 Anthropic PBC, Apache-2.0: rewritten in Haskell, with
-- loops, output, errors and tables of another form.
module Zlib (prototype, decode) where

import Control.Applicative (empty, (<|>))
import Control.Monad (guard)
import Control.Monad.Trans.State.Strict (StateT (..), gets)
import Data.List
  ( genericDrop
  , genericIndex
  , genericLength
  , genericReplicate
  , genericSplitAt
  , genericTake
  , uncons
  )
import Data.Maybe (fromMaybe)
import Data.Word (Word8)
import Numeric.Natural (Natural)

-- | The complete program: from its input to its output and exit status.
prototype :: [Word8] -> ([Word8], Word8)
prototype input = case decode input of
  Just out -> (out, 0)
  Nothing -> ([], 2)

-- | The length of a list, without the overflow of 'length'.
size :: [a] -> Natural
size = genericLength

-- * The zlib format, RFC 1950

decode :: [Word8] -> Maybe [Word8]
decode (cmf : flg : bytes) = do
  guard (isHeader (fromIntegral cmf) (fromIntegral flg))
  (out, trailer) <- inflate bytes
  guard (trailer == bigEndian 4 (adler32 out))
  pure out
decode _ = Nothing

isHeader :: Natural -> Natural -> Bool
isHeader cmf flg =
  cmf `mod` 16 == 8
  && cmf `div` 16 <= 7
  && (cmf * 256 + flg) `mod` 31 == 0
  && even (flg `div` 32)

adler32 :: [Word8] -> Natural
adler32 bytes = s2 * 65536 + s1
 where
  (s1, s2) = foldl' step (1, 0) bytes
  step (a, b) byte =
    let a' = (a + fromIntegral byte) `mod` 65521
    in (a', (b + a') `mod` 65521)

bigEndian :: Natural -> Natural -> [Word8]
bigEndian n = reverse . littleEndian n

littleEndian :: Natural -> Natural -> [Word8]
littleEndian 0 _ = []
littleEndian n v = fromIntegral (v `mod` 256) : littleEndian (n - 1) (v `div` 256)

-- * Bits, RFC 1951, 3.1.1

-- | A parser of bits, each 0 or 1.
type Parser = StateT [Natural] Maybe

lsb :: Natural -> Natural -> [Natural]
lsb 0 _ = []
lsb k v = v `mod` 2 : lsb (k - 1) (v `div` 2)

msb :: Natural -> Natural -> [Natural]
msb 0 _ = []
msb k v = v `div` 2 ^ (k - 1) `mod` 2 : msb (k - 1) v

next :: Parser Natural
next = StateT uncons

count :: Natural -> Parser a -> Parser [a]
count 0 _ = pure []
count n p = do
  x <- p
  xs <- count (n - 1) p
  pure (x : xs)

number :: Natural -> Parser Natural
number k = foldr (\bit n -> n * 2 + bit) 0 <$> count k next

expect :: [Natural] -> Parser ()
expect [] = pure ()
expect (bit : bits) = do
  found <- next
  guard (found == bit)
  expect bits

-- * Prefix codes, RFC 1951, 3.2.2

-- A code is given by the length of the word of each symbol, 0 for no word.

howMany :: Natural -> [Natural] -> Natural
howMany n lengths = size (filter (== n) lengths)

nextCode :: [Natural] -> Natural -> Natural
nextCode _ 0 = 0
nextCode lengths n =
  (nextCode lengths (n - 1) + shorter) * 2
 where
  shorter = if n == 1 then 0 else howMany (n - 1) lengths

word :: [Natural] -> Natural -> [Natural]
word lengths v = msb n (nextCode lengths n + howMany n (genericTake v lengths))
 where
  n = genericIndex lengths v

symbol :: [Natural] -> Parser Natural
symbol lengths = go 0 lengths
 where
  go _ [] = empty
  go v (0 : later) = go (v + 1) later
  go v (_ : later) = (v <$ expect (word lengths v)) <|> go (v + 1) later

-- Kraft's sum, times 2 ^ 15
used :: [Natural] -> Natural
used lengths = sum [2 ^ (15 :: Natural) `div` 2 ^ n | n <- lengths, n /= 0]

isComplete, isLone, isEmpty :: [Natural] -> Bool
isComplete lengths = used lengths == 2 ^ (15 :: Natural)
isLone lengths = used lengths == 2 ^ (14 :: Natural) && howMany 1 lengths == 1
isEmpty lengths = used lengths == 0

-- * The deflate format, RFC 1951

-- | The output, and the bytes from which no bit was read.
inflate :: [Word8] -> Maybe ([Word8], [Word8])
inflate bytes = do
  (out, left) <- runStateT (blocks []) (concatMap (lsb 8 . fromIntegral) bytes)
  pure (out, genericDrop (size bytes - size left `div` 8) bytes)

-- The parsers below take the output so far, and return it with more added.

blocks :: [Word8] -> Parser [Word8]
blocks before = do
  final <- number 1
  kind <- number 2
  out <- block kind before
  if final == 1 then pure out else blocks out

block :: Natural -> [Word8] -> Parser [Word8]
block 0 out = stored out
block 1 out = symbols fixedLengths fixedDistances out
block 2 out = do
  (literals, distances) <- header
  symbols literals distances out
block _ _ = empty

stored :: [Word8] -> Parser [Word8]
stored out = do
  left <- gets size
  _ <- count (left `mod` 8) next
  total <- number 16
  complement <- number 16
  guard (total + complement == 65535)
  bytes <- count total (number 8)
  pure (out ++ map fromIntegral bytes)

symbols :: [Natural] -> [Natural] -> [Word8] -> Parser [Word8]
symbols literals distances = go
 where
  go out = do
    s <- symbol literals
    if | s < 256 -> go (out ++ [fromIntegral s])
       | s == 256 -> pure out
       | otherwise -> do
           n <- matchLength (s - 257)
           distance <- symbol distances >>= matchDistance
           guard (distance <= size out)
           go (copyBack n distance out)

matchLength :: Natural -> Parser Natural
matchLength k = do
  guard (k <= 28)
  extra <- number (genericIndex lengthExtras k)
  pure (genericIndex lengthBases k + extra)

matchDistance :: Natural -> Parser Natural
matchDistance k = do
  guard (k <= 29)
  extra <- number (genericIndex distanceExtras k)
  pure (genericIndex distanceBases k + extra)

-- One byte at a time, so that a match may overlap the bytes that it adds.
copyBack :: Natural -> Natural -> [Word8] -> [Word8]
copyBack 0 _ out = out
copyBack n distance out =
  copyBack (n - 1) distance
           (out ++ [genericIndex out (size out - distance)])

header :: Parser ([Natural], [Natural])
header = do
  hlit <- number 5
  hdist <- number 5
  hclen <- number 4
  guard (hlit <= 29 && hdist <= 29)
  given <- count (hclen + 4) (number 3)
  let lengthCode =
        [fromMaybe 0 (lookup s (zip lengthCodeOrder given)) | s <- [0 .. 18]]
  guard (isComplete lengthCode)
  lengths <- runs lengthCode (hlit + 257 + hdist + 1) []
  let (literals, distances) = genericSplitAt (hlit + 257) lengths
  guard (isComplete literals || isLone literals)
  guard (genericIndex literals (256 :: Natural) /= 0)
  guard (isComplete distances || isLone distances || isEmpty distances)
  pure (literals, distances)

runs :: [Natural] -> Natural -> [Natural] -> Parser [Natural]
runs code total before = do
  s <- symbol code
  more <- run before s
  let lengths = before ++ more
  case compare (size lengths) total of
    LT -> runs code total lengths
    EQ -> pure lengths
    GT -> empty

run :: [Natural] -> Natural -> Parser [Natural]
run before s
  | s < 16 = pure [s]
  | s == 16 = do
      guard (not (null before))
      copies (last before) 3 2
  | s == 17 = copies 0 3 3
  | otherwise = copies 0 11 7
 where
  copies n least extraBits = do
    extra <- number extraBits
    pure (genericReplicate (least + extra) n)

-- * The tables of RFC 1951

fixedLengths, fixedDistances :: [Natural]
fixedLengths =
  genericReplicate n144 8 ++ genericReplicate n112 9
  ++ genericReplicate n24 7 ++ genericReplicate n8 8
 where
  n144, n112, n24, n8 :: Natural
  (n144, n112, n24, n8) = (144, 112, 24, 8)
fixedDistances = genericReplicate (32 :: Natural) 5

lengthBases, lengthExtras, distanceBases, distanceExtras, lengthCodeOrder
  :: [Natural]
lengthBases =
  [ 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59
  , 67, 83, 99, 115, 131, 163, 195, 227, 258 ]
lengthExtras =
  [ 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3
  , 4, 4, 4, 4, 5, 5, 5, 5, 0 ]
distanceBases =
  [ 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513
  , 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 ]
distanceExtras =
  [ 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8
  , 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 ]
lengthCodeOrder = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
