-- | What `decode` is for: it reads back what a writer wrote by RFC 1950 and RFC
-- 1951, in stored blocks, with the fixed code and with codes that the block
-- defines. It refuses a stream that was cut, that goes on after its end, or
-- that has another check sum. `prototype` returns the status too.
--
-- The writer uses the definitions of the RFC as they are there and shares
-- nothing with the program. What it never writes is covered by single, known
-- streams.
-- no answer up to 100: decode: with some of the changed functions the properties have no answer within the time limit
-- no answer: prototype: with hardly any of the changed functions do the properties have an answer within the time limit
module ZlibProps where

import Data.List (genericDrop, genericLength, genericReplicate, genericTake, nub, sort)
import Data.Word (Word16, Word8)
import Say
import Zlib

-- | A byte; or a copy, 3 to 258 bytes long, of the output from that far back.
type Token = Either Word8 (Word8, Word16)

-- | The length, as an `Integer`: an `Int` would be below 0 from 2^63 elements
-- on.
size :: [a] -> Integer
size = genericLength

-- | The output with that of one more token added.
grown :: [Word8] -> Token -> [Word8]
grown out t = case t of
  Right (n, d) | not (null out) -> out ++ genericTake (3 + toInteger n) (cycle (genericDrop (size out - distance out d) out))
  _ -> out ++ [literal t]

-- | At most 32768, the largest distance in the RFC.
distance :: [Word8] -> Word16 -> Integer
distance out d = 1 + toInteger d `mod` min 32768 (size out)

-- | A copy stands for a byte if there is no output yet.
literal :: Token -> Word8
literal = either id fst

-- | The bits of a number, the lowest first.
low :: Int -> Int -> [Int]
low k n = [n `div` 2 ^ i `mod` 2 | i <- [0 .. k - 1]]

-- | A symbol, and the bits after its word.
type Mark = (Int, [Int])

-- | The mark of a number: from @2 ^ (k + 1)@ on there are @2 ^ k@ symbols for
-- each doubling.
mark :: Int -> Int -> Mark
mark k n = (2 ^ k * more + n `div` 2 ^ more, low more n)
  where more = length (takeWhile (<= n) [2 ^ i | i <- [k + 1 ..]])

-- | For each token its mark and, for a copy, that of its distance.
marks :: [Word8] -> [Token] -> [(Mark, [Mark])]
marks _ [] = [((256, []), [])]
marks out (t : ts) = this : marks (grown out t) ts
  where
    this = case t of
      Right (n, d) | not (null out) -> (if n == 255 then (285, []) else let (s, bits) = mark 2 (fromIntegral n) in (257 + s, bits), [mark 1 (fromInteger (distance out d - 1))])
      _ -> ((fromIntegral (literal t), []), [])

-- | The word of a symbol in the code with these lengths: the words before it,
-- by length and then by symbol, take up the space below it.
word' :: [Int] -> Int -> [Int]
word' lengths v = reverse (low l (sum [2 ^ (l - k) | (u, k) <- zip [0 ..] lengths, k /= 0, (k, u) < (l, v)]))
  where l = lengths !! v

fixed, even', thin :: [(Mark, [Mark])] -> ([Int], [Int])
fixed _ = (replicate 144 8 ++ replicate 112 9 ++ replicate 24 7 ++ replicate 8 8, replicate 32 5)
even' _ = (replicate 226 8 ++ replicate 60 9, replicate 2 4 ++ replicate 28 5)
-- | Words only for the symbols that occur, of 1, 2, 3 and more bits. This works
-- for 16 symbols at most, since a word has 15 bits at most.
thin ms = (chain (fst (used ms)), chain (snd (used ms)))
  where chain ss = let us = sort (nub ss) in [maybe 0 (\i -> min i (max 1 (length us - 1))) (lookup v (zip us [1 ..])) | v <- [0 .. maximum (0 : us)]]

-- | The symbols of these marks, and those of their distances.
used :: [(Mark, [Mark])] -> ([Int], [Int])
used ms = ([s | ((s, _), _) <- ms], [s | (_, [(s, _)]) <- ms])

-- | The thin code if no more than so many symbols occur, else the even one.
fitting :: Int -> [(Mark, [Mark])] -> ([Int], [Int])
fitting most ms = if few (fst (used ms)) && few (snd (used ms)) then thin ms else even' ms
  where few ss = length (nub ss) <= most

-- | The lengths of the codes, which are themselves written in a code, with
-- marks for runs.
header' :: ([Int], [Int]) -> [Int]
header' = headerBy (replicate 13 4 ++ replicate 6 5)

-- | The same in the code with these lengths.
headerBy :: [Int] -> ([Int], [Int]) -> [Int]
headerBy own (ls, ds) = low 5 (length ls - 257) ++ low 5 (length ds - 1) ++ low 4 15
  ++ concat [low 3 (own !! s) | s <- [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]] ++ concat [word' own s ++ bits | (s, bits) <- runs' (-1) (ls ++ ds)]

runs' :: Int -> [Int] -> [Mark]
runs' _ [] = []
runs' before (x : xs)
  | x == 0 && n >= 11 = (18, low 7 (min 138 n - 11)) : next (min 138 n)
  | x == 0 && n >= 3 = (17, low 3 (n - 3)) : next n
  | x == before && n >= 3 = (16, low 2 (min 6 n - 3)) : next (min 6 n)
  | otherwise = (x, []) : next 1
  where { n = length (takeWhile (== x) (x : xs)); next k = runs' x (drop k (x : xs)) }

-- | A block of the kind that the number says, after this output and these bits;
-- a stored one has 65535 bytes at most. The fixed and the even code are rare,
-- since `decode` takes long for codes with many words.
block' :: Int -> ([Word8], [Int]) -> (Word8, [Token]) -> ([Word8], [Int])
block' final (out, bits) (kind, ts) = (new, bits ++ final : rest)
  where
    rest | kind `mod` 10 == 0 && n <= 65535 = 0 : 0 : genericReplicate (negate (size bits + 3) `mod` 8) 0 ++ low 16 (fromInteger n) ++ low 16 (65535 - fromInteger n) ++ concatMap (low 8 . fromIntegral) (genericDrop (size out) new)
         | 10 < kind && kind < 15 = 1 : 0 : body (fixed ms) ms
         | 20 < kind && kind < 25 = 0 : 1 : header' (even' ms) ++ body (even' ms) ms
         | otherwise = 0 : 1 : header' (fitting 16 ms) ++ body (fitting 16 ms) ms
    new = foldl grown out ts
    n = size new - size out
    ms = marks out ts

body :: ([Int], [Int]) -> [(Mark, [Mark])] -> [Int]
body (ls, ds) ms = concat [word' ls s ++ more ++ concat [word' ds r ++ far | (r, far) <- d] | ((s, more), d) <- ms]

type Blocks = [(Word8, [Token])]

-- | The output of the blocks, and their bits.
blocks' :: Blocks -> ([Word8], [Int])
blocks' [] = blocks' [(1, [])]
blocks' bs = block' 1 (foldl (block' 0) ([], []) (init bs)) (last bs)

bytes :: [Int] -> [Word8]
bytes [] = []
bytes bits = fromIntegral (sum (zipWith (*) bits (map (2 ^) [0 :: Int .. 7]))) : bytes (drop 8 bits)

-- | The two bytes at the front, for a window that is large enough and any
-- level. The four at the end, `back`, are the sum of the sums, followed by
-- the sum of the bytes.
front :: Word8 -> [Word8] -> [Word8]
front w out = [fromIntegral cmf, fromIntegral (level + negate (cmf * 256 + level) `mod` 31)]
  where { window = fromIntegral w `mod` 8; cmf = 8 + 16 * (if size out <= 2 ^ (8 + window) then window else 7); level = 64 * (fromIntegral w `div` 64) :: Int }

back :: [Word8] -> [Word8]
back out = concat [[fromIntegral (s `div` 256), fromIntegral (s `mod` 256)] | s <- [sum (drop 1 sums) `mod` 65521, last sums `mod` 65521]]
  where sums = scanl (+) 1 (map toInteger out)

written :: Word8 -> Blocks -> [Word8]
written w bs = case blocks' bs of (out, bits) -> front w out ++ bytes bits ++ back out

-- not proved: the proof of `symbols` consists of separate modules, not of hand files, so a tree of properties cannot reuse it; the rest of `decode` has no proof
p_readsBack :: Word8 -> Blocks -> Say
p_readsBack w bs = is (decode (written w bs) == Just (fst (blocks' bs)))

-- not proved: for most of `decode` there is no proof that its plain function agrees with its Core
p_refuses :: Word8 -> Blocks -> Word16 -> Say
p_refuses w bs n = is (decode (case n `mod` 3 of
    0 -> genericTake (toInteger (n `div` 3) `mod` size input) input
    1 -> input ++ [fromIntegral n]
    _ -> init input ++ [last input + 1]) == Nothing)
  where input = written w bs

-- | No stream has fewer than 8 bytes: two in front, two for the shortest block
-- and four for the check sum.
-- not proved: for most of `decode` there is no proof that its plain function agrees with its Core
p_short :: [Word8] -> Say
p_short input = is (decode (take 7 input) == Nothing)

-- | Two blocks that the RFC forbids: a stored one whose two copies of the
-- length do not agree, and one with a code of 288 symbols.
-- not proved: for most of `decode` there is no proof that its plain function agrees with its Core
p_badBlocks :: [Token] -> Word8 -> Say
p_badBlocks ts k = is (decode (stream (1 : replicate 7 0 ++ low 16 1 ++ low 16 (65534 + fromIntegral k) ++ low 8 7) [7]) == (if k == 0 then Just [7] else Nothing))
  /\ is (decode (stream (1 : 0 : 1 : header' (fixed ms) ++ body (fixed ms) ms) (foldl grown [] ts)) == Nothing)
  where
    ms = marks [] ts
    stream bits out = front 7 out ++ bytes bits ++ back out

-- | The two bytes at the front: the kind is 8, the window at most 7, no
-- dictionary is required, and the two are a multiple of 31.
-- not proved: for most of `decode` there is no proof that its plain function agrees with its Core
p_front :: Word8 -> Word8 -> Word8 -> Word8 -> Say
p_front kind window flags off = is ((decode (fromIntegral cmf : fromIntegral flg : drop 2 (written 7 [(0, [Left kind])])) /= Nothing)
    == (cmf `mod` 16 == 8 && cmf < 128 && (cmf * 256 + flg) `mod` 31 == 0 && even (flg `div` 32)))
  where
    cmf = (if kind < 4 then 8 else fromIntegral kind `mod` 16) + 16 * (fromIntegral window `mod` 16) :: Int
    level = 32 * (fromIntegral flags `mod` 8)
    flg = (level + negate (cmf * 256 + level) `mod` 31 + (if off < 4 then 0 else fromIntegral off)) `mod` 256

-- | A complete stream and one that was cut, tested by the output and the status
-- of the complete program.
-- not proved: not attempted yet
p_prototype :: Word8 -> Blocks -> Word16 -> Say
p_prototype w bs n = is (prototype input == (fst (blocks' bs), 0)) /\ is (prototype (genericTake (toInteger n `mod` size input) input) == ([], 2))
  where input = written w bs

-- | Codes with unused room, with which everything that is written could be
-- read: the code of the lengths, and the code of the bytes with each word one
-- bit longer than necessary.
-- not proved: not attempted yet
p_roomLeft :: [Token] -> Say
p_roomLeft ts = is (decode (stream (headerBy (replicate 12 4 ++ replicate 7 5) code ++ body code ms)) == Nothing) /\ is (decode (stream (header' longer ++ body longer ms)) == Nothing)
  where
    ms = marks [] ts
    code = fitting 15 ms
    longer = (map (\l -> if l == 0 then 0 else l + 1) (fst code), snd code)
    stream bits = front 7 out ++ bytes (1 : 0 : 1 : bits) ++ back out
    out = foldl grown [] ts

-- | Cases of `p_readsBack` that no test of small values covers: the first and
-- the last distance of each symbol from 20 on.
-- not proved: not attempted yet
p_farBack :: Say
p_farBack = is (decode (written 7 bs) == Just (fst (blocks' bs)))
  where
    bs = [ (0, map Left [0 .. 250] ++ replicate 127 (Right (255, 250)))
         , (11, [Right (0, d) | d <- 250 : 32767 : concat [[2 ^ k - 1, 2 ^ k, 3 * 2 ^ (k - 1) - 1, 3 * 2 ^ (k - 1)] | k <- [10 .. 14 :: Int]]]) ]

-- | One more case: with 16 different bytes and the end, the longest word of the
-- thin code would have 16 bits.
-- not proved: not attempted yet
p_sixteenBytes :: Say
p_sixteenBytes = is (decode (written 0 [(1, map Left [0 .. 15])]) == Just [0 .. 15])

-- | Streams made by streams.py, without the writer above. Each breaks one rule
-- and would be read if that rule were left out; zlib refuses each for that
-- reason.
wrongStreams :: [[Word8]]
wrongStreams =
  [ [120, 1, 75, 4, 66, 0, 3, 206, 1, 133]  -- a copy from before the first byte
  -- the symbol 286, for which there is no length
  , [120, 1, 75, 28, 3, 0, 0, 98, 0, 98]
  -- the symbol 30, for which there is no distance
  , [120, 1, 75, 4, 62, 0, 3, 206, 1, 133]
  -- a block of the kind 3
  , [120, 1, 7, 224, 73, 146, 36, 73, 146, 109, 219, 142, 117, 205, 127, 18, 11, 4, 0, 98, 0, 98]
  -- 287 lengths for the symbols
  , [120, 1, 245, 224, 73, 146, 36, 73, 146, 109, 219, 142, 117, 205, 127, 18, 107, 40, 2, 0, 98, 0, 98]
  -- 31 lengths for the distances
  , [120, 1, 5, 254, 73, 146, 36, 73, 146, 109, 219, 142, 117, 205, 127, 18, 107, 40, 2, 0, 98, 0, 98]
  -- a code with one word too many
  , [120, 1, 237, 224, 73, 146, 36, 73, 146, 109, 219, 142, 117, 205, 127, 18, 107, 34, 31, 4, 0, 98, 0, 98]
  -- a code with unused room beside its word of one bit
  , [120, 1, 5, 224, 73, 146, 36, 73, 146, 109, 219, 142, 117, 157, 249, 15, 226, 128, 20, 1, 38, 0, 196]
  -- a single distance, with a word of two bits
  , [120, 1, 13, 224, 73, 146, 36, 73, 146, 109, 219, 142, 117, 239, 249, 15, 98, 239, 205, 4, 3, 206, 1, 133]
  -- a run of three zeros where only one length is left
  , [120, 1, 5, 224, 73, 146, 36, 73, 146, 109, 219, 142, 117, 205, 127, 18, 171, 33, 0, 98, 0, 98]
  -- repeats the length before, where there is none
  , [120, 1, 5, 224, 73, 146, 36, 73, 146, 109, 219, 22, 51, 93, 243, 159, 196, 2, 1, 0, 98, 0, 98]
  ]

-- | Streams that the writer above never writes, with the bytes that zlib reads
-- from them.
rightStreams :: [([Word8], [Word8])]
rightStreams =
  -- 18 of the 19 lengths of the code for the lengths
  [ ([120, 1, 13, 193, 73, 146, 36, 73, 146, 108, 219, 181, 222, 187, 255, 69, 220, 123, 14, 62, 5, 186, 1, 232], [97, 98, 97, 98, 97])
  -- a run from the lengths of the symbols into those of the distances
  , ([120, 1, 74, 76, 2, 52, 132, 39, 73, 146, 36, 73, 182, 109, 59, 255, 89, 175, 162, 1, 13, 200, 3, 16], [97, 98, 98, 98, 98, 98, 98, 98])
  -- made by zlib, in a block that defines its code
  , ([120, 156, 21, 138, 177, 13, 0, 0, 12, 130, 110, 37, 14, 60, 224, 255, 169, 93, 36, 1, 165, 37, 56, 132, 26, 136, 15, 77, 105, 54, 159, 222, 239, 32, 19, 178, 116, 113, 64, 22, 87], [103, 97, 116, 116, 97, 99, 97, 103, 97, 116, 116, 99, 97, 116, 103, 99, 97, 97, 99, 103, 116, 103, 99, 97, 103, 103, 99, 116, 97, 116, 99, 99, 116, 97, 103, 97, 116, 116, 103, 99, 97, 97, 116, 116, 99, 103, 97, 99, 99, 116, 103, 97, 103, 99, 116])
  ]

-- not proved: for most of `decode` there is no proof that its plain function agrees with its Core
p_wrongStreams :: Say
p_wrongStreams = is (all (\s -> decode s == Nothing) wrongStreams)

-- not proved: for most of `decode` there is no proof that its plain function agrees with its Core
p_rightStreams :: Say
p_rightStreams = is (all (\(s, out) -> decode s == Just out) rightStreams)
