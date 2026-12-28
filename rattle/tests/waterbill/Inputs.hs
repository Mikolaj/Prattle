-- | Inputs for the tests of `WaterBillProgram`: `edges`, which are all tried;
-- `input`, which is generated; and `long n`, which has n bytes or slightly
-- more and gives a long output too.
module Inputs (kinds, edges, input, long, smaller) where

import Data.Word (Word8)
import Test.QuickCheck

bytes :: String -> [Word8]
bytes = map (fromIntegral . fromEnum)

-- | Few lines, amounts that are just valid or just not, no use at all, a loss
-- of zero or below, places that lost the same, and all of this with numbers
-- around 2^64 and with 400 digits.
edges :: [[Word8]]
edges = map bytes (["", "\n", " ", "bill 1.00\nmain 0 0\n", "bill 1.00\n\nmain 0 0\n   \n"]
  ++ [unlines ["bill " ++ amount, "main 0 3", "Ada 0 1", "Bob 0 1"] | amount <- ["0.00", "1", "1.", ".50", "1.5", "1.505", "1.5x", "1..5", "1.0.0", "1.00.00", "-1.00", "007.05"]]
  ++ [unlines (("bill " ++ show cents ++ ".07") : ("main 0 " ++ show (sum uses + loss)) : [name ++ " 5 " ++ show (u + 5) | (name, u) <- zip ["Ada", "main", "bill", "7", "007"] uses])
     | cents <- [0, 1, 100, 2 ^ (64 :: Int), 10 ^ (400 :: Int) - 1 :: Integer], uses <- [[0], [0, 0, 0], [1, 1, 1], [3, 0, 3], [1, 2, 3, 4, 5], [2 ^ (64 :: Int) - 1, 1], [10 ^ (400 :: Int), 1, 1]], loss <- [0, 1, 2, 2 ^ (64 :: Int)]]
  ++ [unlines ["bill 1.00", "main 0 3", "Ada 0 2", "Bob 0 2"], unlines ["bill 1.00", "main 3 0", "Ada 3 0", "Ada 0 3", "Ada 0", "ada 0 0", "Ada 0 1"]])

input :: Gen [Word8]
input = frequency [(6, bill), (5, bill >>= slip), (2, bill >>= slip >>= slip), (1, arbitrary), (1, listOf (elements (bytes " \n\n.019Ab")))]

bill :: Gen [Word8]
bill = do
  big <- frequency [(4, pure 2), (2, pure 5), (1, pure 25), (1, pure 200)] :: Gen Int
  let number = choose (1, big) >>= \n -> choose (0, 10 ^ n) :: Gen Integer
      written n = (\k -> replicate k '0' ++ show n) <$> frequency [(5, pure 0), (1, choose (1, 30))]
      meter name use = (\old gap -> \a b -> unwords [name, a, gap ++ b]) <$> number <*> elements ["", "", " "] >>= \f -> number >>= \old -> f <$> written old <*> written (old + use)
  n <- choose (1, 9 :: Int)
  uses <- vectorOf n (frequency [(3, choose (0, 4)), (1, pure 0), (2, number)])
  loss <- frequency [(3, choose (0, 5)), (2, number), (1, choose (negate (min 3 (sum uses)), 0))]
  names <- vectorOf n (frequency [(9, vectorOf 4 (elements "abcD0.-")), (1, elements ["Ada", "main"])])
  cents <- (\a b c -> show a ++ ['.', b, c]) <$> number <*> choose ('0', '9') <*> choose ('0', '9')
  first <- meter "main" (sum uses + loss)
  others <- mapM (uncurry meter) (zip names uses)
  gaps <- vectorOf (n + 2) (frequency [(8, pure "\n"), (1, pure " \n"), (1, pure "\n\n"), (1, pure "\n  \n")])
  pure (bytes (concat (zipWith (++) (("bill " ++ cents) : first : others) gaps)))

-- | One byte is removed, inserted or replaced.
slip :: [Word8] -> Gen [Word8]
slip l = do
  i <- choose (0, length l)
  b <- frequency [(3, elements (bytes " \t.-019aA\n")), (1, arbitrary)]
  elements [take i l ++ drop (i + 1) l, take i l ++ [b] ++ drop i l, take i l ++ [b] ++ drop (i + 1) l]

smaller :: [Word8] -> [[Word8]]
smaller = shrink

kinds :: [Word8] -> ([Word8], Word8) -> [(String, Bool)]
kinds _ (out, _) = [("an answer with more than 19 digits", any (\a -> length a > 19 && all (`elem` "0123456789.") a) (words (map (toEnum . fromIntegral) out)))]

long :: Int -> [Word8]
long n = bytes "bill 1.00\nmain 0 0\n" ++ concat (replicate (n `div` 6 + 1) (bytes "Ada 0\n"))
