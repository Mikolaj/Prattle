-- | Inputs for the tests of `LoanProgram`: `edges`, which are all tried;
-- `input`, which is generated; and `long n`, which has n bytes or slightly
-- more and gives a long output too.
module Inputs (kinds, edges, input, long, smaller) where

import Data.Word (Word8)
import Test.QuickCheck

bytes :: String -> [Word8]
bytes = map (fromIntegral . fromEnum)

loans, often :: [String]
loans = ["plan1", "plan2", "plan4", "plan5", "postgraduate"]
often = ["weekly", "twoweekly", "fourweekly", "monthly"]

-- | An amount in pence, written as pounds and pence.
money :: Integer -> String
money n
  | n < 0 = '-' : money (negate n)
  | otherwise = show (n `div` 100) ++ "." ++ show (n `div` 10 `mod` 10) ++ show (n `mod` 10)

-- | For each loan and each pay period: the pays around the threshold, around
-- each of the first points where the answer grows by a pound, and around 2^63
-- and 2^64, in pounds and in pence.
edges :: [[Word8]]
edges = [bytes (unlines (asked loan paid)) | loan <- loans, paid <- often]

asked :: String -> String -> [String]
asked loan paid = [unwords [loan, paid, pay] | pay <- map money pence ++ map show large ++ [zeros ++ money n | zeros <- ["0", "0000000000000000000000000"], n <- [0, 5, 65000]]]
  where
    pence = [m * 100 | m <- [0 .. 12]] ++ [y * 100 `div` t + k | y <- [26900, 29385, 33795, 25000, 21000], t <- [52, 26, 13, 12], k <- [-2 .. 2]]
      ++ [y * 100 `div` t + k + (p * 10000) `div` r | y <- [26900, 29385, 33795, 25000, 21000], t <- [52, 26, 13, 12], r <- [6, 9], p <- [1, 2, 9, 10], k <- [-1 .. 2]] ++ large
    large = [q * d + k | q <- [2 ^ (63 :: Int), 2 ^ (64 :: Int)], (d, back) <- [(1, 0), (1, 1), (100, 0)], k <- [negate back - 20 .. 20]] ++ [2 ^ (64 :: Int) `div` d + k | d <- [6, 9, 100, 600, 900], k <- [-3 .. 3]] ++ [10 ^ (400 :: Int) - 1]

input :: Gen [Word8]
input = frequency
  [ (12, (\ls end -> concatMap (++ [10]) ls ++ end) <$> scale (`div` 8) (listOf line) <*> frequency [(3, pure []), (2, line)])
  , (1, arbitrary)
  , (1, listOf (elements (bytes " \t\r\n\n-.05plan1 weekly")))
  ]

line :: Gen [Word8]
line = frequency [(8, question), (3, question >>= slip), (1, pure []), (1, bytes <$> listOf (elements " \t\r")), (1, filter (/= 10) <$> arbitrary), (1, wordsOnly)]
  where wordsOnly = bytes . unwords <$> listOf (elements (loans ++ often ++ ["650.00", "-", "plan3", "0"]))

question :: Gen [Word8]
question = (\a loan b how c n d -> bytes (concat [a, loan, b, how, c, n, d])) <$> blanks 0 <*> (elements loans >>= capitals) <*> blanks 1 <*> (elements often >>= capitals) <*> blanks 1 <*> pay <*> blanks 0
  where
    blanks n = frequency [(5, pure (replicate n ' ')), (1, (++ replicate n '\t') <$> resize 3 (listOf (elements " \t\r")))]
    capitals w = frequency [(3, pure w), (1, mapM (\c -> elements [c, if c >= 'a' && c <= 'z' then toEnum (fromEnum c - 32) else c]) w)]

pay :: Gen String
pay = do
  pounds <- frequency
    [ (6, show <$> choose (0, 6000 :: Integer)), (1, show <$> choose (0, 9 :: Integer))
    , (2, (\e k -> show (e + k)) <$> elements [2 ^ (63 :: Int), 2 ^ (64 :: Int), 2 ^ (63 :: Int) `div` 100, 2 ^ (64 :: Int) `div` 100, 2 ^ (64 :: Int) `div` 900] <*> choose (-30, 30 :: Integer))
    , (1, choose (100, 700) >>= \n -> vectorOf n (choose ('0', '9')))
    ]
  zeros <- frequency [(5, pure ""), (1, choose (1, 40) >>= \n -> pure (replicate n '0'))]
  pence <- frequency [(1, pure ""), (3, (\a b -> ['.', a, b]) <$> choose ('0', '9') <*> choose ('0', '9'))]
  minus <- frequency [(9, pure ""), (1, pure "-")]
  pure (minus ++ zeros ++ pounds ++ pence)

-- | One byte is removed, inserted or replaced.
slip :: [Word8] -> Gen [Word8]
slip l = do
  i <- choose (0, length l)
  b <- frequency [(3, elements (bytes " \t.,-+0159pAZ[@/:")), (1, arbitrary `suchThat` (/= 10))]
  elements [take i l ++ drop (i + 1) l, take i l ++ [b] ++ drop i l, take i l ++ [b] ++ drop (i + 1) l]

smaller :: [Word8] -> [[Word8]]
smaller = shrink

kinds :: [Word8] -> ([Word8], Word8) -> [(String, Bool)]
kinds _ (out, _) = [("an answer of more than 19 digits", any (\a -> length a > 19 && all (`elem` "0123456789") a) (lines (map (toEnum . fromIntegral) out)))]

long :: Int -> [Word8]
long n = concat (replicate (n `div` 20 + 1) (bytes "plan1 weekly 650.00\n"))
