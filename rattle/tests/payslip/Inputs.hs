-- | Inputs for the tests of `PayslipProgram`: `edges`, which are all tried;
-- `input`, which is generated; and `long n`, which has n bytes or slightly
-- more and gives a long output too.
module Inputs (kinds, edges, input, long, smaller) where

import Data.Word (Word8)
import Test.QuickCheck

bytes :: String -> [Word8]
bytes = map (fromIntegral . fromEnum)

-- | Rates around each power of 2 and 10 where a machine number, or the
-- splitting of the rate at 120,000, could reach its limit, and small and very
-- large ones, with leading zeros or a minus sign.
rates :: [String]
rates = [sign ++ zeros ++ show n | sign <- ["", "-"], zeros <- ["", "0", replicate 30 '0'], n <- numbers]
  where
    numbers = [0 .. 12] ++ [60, 99, 100, 101, 119, 120, 121, 1500, 1235] ++ [m * p + k | p <- [12000, 120000, 1200000, 2 ^ (32 :: Int), 2 ^ (63 :: Int), 2 ^ (64 :: Int), 2 ^ (127 :: Int), 2 ^ (128 :: Int), 120000 * 2 ^ (64 :: Int)], m <- [1, 7], k <- [-1 .. 1]] ++ [10 ^ (400 :: Int) - 1, 10 ^ (400 :: Int)] :: [Integer]

clocks :: [[String]]
clocks = [[], ["Mon 00:00-00:01"], ["Sun 00:00-00:01"], ["Sun 23:59-00:00"], replicate 2 "Mon 09:00-09:15", ["Mon 08:00-08:00", "Tue 08:00-00:00"], ["Mon 08:00-08:00", "Tue 08:00-00:00", "Wed 00:00-00:01"], replicate 60 "Sun 08:00-08:00", ["Mon 08:00-08:00", ""]]

input :: Gen [Word8]
input = frequency
  [ (12, (\r ls end -> bytes r ++ [10] ++ concat ls ++ end) <$> rate <*> scale (`div` 3) (listOf ended) <*> frequency [(2, pure []), (1, line)])
  , (1, arbitrary)
  , (1, listOf (elements (bytes "\r\n\n-:019Mon Sun"))) ]
  where ended = (++) <$> line <*> frequency [(4, pure [10]), (1, pure [13, 10])]

rate :: Gen String
rate = frequency
  [ (6, show <$> choose (0, 5000 :: Integer)), (3, elements rates), (2, choose (1, 60) >>= \n -> vectorOf n (choose ('0', '9')))
  , (1, elements ["", "-", "+5", " 5", "5 ", "15.00", "--5", "1\r"]), (1, map toEnum <$> listOf (choose (32, 255))) ]

line :: Gen [Word8]
line = frequency [(10, shift), (3, shift >>= slip), (1, pure []), (1, filter (/= 10) <$> arbitrary)]

shift :: Gen [Word8]
shift = (\d a b c e -> bytes (d ++ " " ++ a ++ ":" ++ b ++ "-" ++ c ++ ":" ++ e)) <$> elements ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun", "Sun"] <*> two 23 24 <*> two 59 60 <*> two 23 24 <*> two 59 60
  where two good bad = (\n -> drop 1 (show (100 + n))) <$> frequency [(60, choose (0, good)), (1, choose (bad, 99 :: Int))]

-- | One byte is removed, inserted or replaced.
slip :: [Word8] -> Gen [Word8]
slip l = do
  i <- choose (0, length l)
  b <- frequency [(3, elements (bytes " \r.,-:0123456789/SsMm")), (1, arbitrary `suchThat` (/= 10))]
  elements [take i l ++ drop (i + 1) l, take i l ++ [b] ++ drop i l, take i l ++ [b] ++ drop (i + 1) l]

-- | Each rate with each list of clock times.
edges :: [[Word8]]
edges = [bytes (unlines (r : c)) | r <- rates, c <- clocks]

smaller :: [Word8] -> [[Word8]]
smaller = shrink

kinds :: [Word8] -> ([Word8], Word8) -> [(String, Bool)]
kinds _ (out, status) = [("no slip", refused), ("a slip with bad lines", status == 1 && not refused), ("overtime", not (refused || "Overtime 0:00" `elem` text)), ("a pay of more than 19 digits", any (\l -> take 4 l == "Pay " && length l > 26) text)]
  where text = lines (map (toEnum . fromIntegral) out); refused = any ((== "error") . take 5) (take 1 text)

long :: Int -> [Word8]
long n = bytes "1500\n" ++ concat (replicate (n `div` 9 + 1) (bytes "Mon 9:00\n"))
