-- | The till receipt of a corner shop.
module Receipt (Item (..), receipt) where

import Control.Monad (guard)
import Data.Char (isAsciiLower, isAsciiUpper, isDigit)
import Data.Map.Strict (Map)
import Data.Map.Strict qualified as Map
import Data.Maybe (fromMaybe)
import Text.Printf (printf)

data Item = Item
  { code  :: String
  , name  :: String
  , price :: Integer  -- ^ in pence; negative counts as zero
  , every :: Integer  -- ^ of each full `every` pieces one is free; below 2 none
  }
  deriving (Show, Eq)

receipt :: [Item] -> [String] -> String
receipt items scans =
  unlines $
    concatMap articleLines sales
      ++ [fit 20 "TOTAL" ++ right 9 (money (sum (map toPay sales)))]
      ++ ["Not read: " ++ show (notRead till) | notRead till > 0]
  where
    till = foldl' (scan (priceList items)) (Till [] Map.empty 0) scans
    sales = [ Sale item n
            | item <- order till, let n = piecesOf till item, n > 0 ]

-- * The price list

-- | The items by code. Items with a wrong code are left out, and of several
-- items with one code the first stays.
priceList :: [Item] -> Map String Item
priceList items =
  Map.fromListWith (\_later first -> first)
    [(code item, item) | item <- items, isCode (code item)]

isCode :: String -> Bool
isCode text = not (null text) && all plain text
  where plain c = isAsciiUpper c || isAsciiLower c || isDigit c

-- * The scans

-- | The till after some of the scans.
data Till = Till
  { order   :: ![Item]
      -- ^ in the order in which their codes first came in an accepted scan
  , pieces  :: !(Map String Integer)
      -- ^ how many there are at this moment, by code; never negative
  , notRead :: !Integer
  }

piecesOf :: Till -> Item -> Integer
piecesOf till item = Map.findWithDefault 0 (code item) (pieces till)

-- | Processes one more scan. It is accepted if the @do@ is executed to its end.
scan :: Map String Item -> Till -> String -> Till
scan prices till text = fromMaybe till {notRead = notRead till + 1} $ do
  (scanned, change) <- readScan text
  item <- Map.lookup scanned prices
  let after = piecesOf till item + change
  guard (after >= 0)
  Just till
    { order = if scanned `Map.member` pieces till
              then order till
              else order till ++ [item]
    , pieces = Map.insert scanned after (pieces till)
    }

-- | The code in a scan and the change in pieces, which is negative when they
-- are taken back.
readScan :: String -> Maybe (String, Integer)
readScan ('-' : text) = do
  (scanned, n) <- readPieces text
  Just (scanned, negate n)
readScan text = readPieces text

-- | A scan without its minus: @TEA@ or @TEA*12@.
readPieces :: String -> Maybe (String, Integer)
readPieces text = case break (== '*') text of
  (scanned, "")
    | isCode scanned -> Just (scanned, 1)
  (scanned, '*' : digits)
    | isCode scanned, all isDigit digits, length digits `elem` [1 .. 3] ->
        Just (scanned, read digits)
  _ -> Nothing

-- * The amounts

-- | An article on the receipt, with its number of pieces, which is positive.
data Sale = Sale Item Integer

-- | The amount before the offer.
amount :: Sale -> Integer
amount (Sale item n) = n * pence item

-- | The number of pieces that the offer makes free.
free :: Sale -> Integer
free (Sale item n)
  | every item < 2 = 0
  | otherwise = n `div` every item

amountOff :: Sale -> Integer
amountOff sale@(Sale item _) = free sale * pence item

toPay :: Sale -> Integer
toPay sale = amount sale - amountOff sale

pence :: Item -> Integer
pence item = max 0 (price item)

-- * The print

articleLines :: Sale -> [String]
articleLines sale@(Sale item n) =
  [fit 16 (name item) ++ right 4 (show n) ++ right 9 (money (amount sale))]
    ++ [ fit 20 "  offer" ++ right 9 ("-" ++ money (amountOff sale))
       | free sale > 0 ]

-- | Pence, not negative, as pounds: 960 is @9.60@.
money :: Integer -> String
money p = printf "%d.%02d" (p `div` 100) (p `mod` 100)

-- | Cut or filled to the width.
fit :: Int -> String -> String
fit width text = take width (text ++ repeat ' ')

-- | Right-aligned in the width; a wider text stays as it is.
right :: Int -> String -> String
right width text = replicate (width - length text) ' ' ++ text
