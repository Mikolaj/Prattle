-- | The till receipt of a corner shop.
module Receipt
  ( -- * The wish
    Item (..), receipt
    -- * The price list
  , priceList, isCode, isPlain, withCode
    -- * Scans
  , Till (..), Basket, scanAll, scanOne, accepted, change
  , readScan, readPieces, number, allOf
    -- * The receipt
  , printed, articleLines, articleLine, offerLine, totalLine, notReadLine
    -- * Amounts
  , pricePaid, fullAmount, freePieces, amountOff, total
    -- * Layout
  , filled, rightIn, spaces, money, decimal, digit
  ) where

import Data.Char (isAsciiLower, isAsciiUpper, isDigit, ord)

-- | An article of the price list. The price is in pence; @every = 3@ means
-- that one of each full three bought is free.
data Item = Item
  { code :: String
  , name :: String
  , price :: Integer
  , every :: Integer
  }

-- | The receipt for a price list and the scans, in the order they were made.
receipt :: [Item] -> [String] -> String
receipt items scans = printed (scanAll (priceList items) (Till [] 0) scans)

-- The price list

-- | The items that count: those with a proper code. Repeats of a code are
-- still there, but 'withCode' never finds them.
priceList :: [Item] -> [Item]
priceList items = [item | item <- items, isCode (code item)]

-- | One or more plain letters and digits.
isCode :: String -> Bool
isCode "" = False
isCode text = allOf isPlain text

isPlain :: Char -> Bool
isPlain c = isAsciiUpper c || isAsciiLower c || isDigit c

-- | The first item with this code; later ones are repeats, to be ignored.
withCode :: String -> [Item] -> Maybe Item
withCode wanted items = case [item | item <- items, code item == wanted] of
  [] -> Nothing
  first : _ -> Just first

-- Scans

-- | The basket so far, and how many scans were not read.
data Till = Till Basket Integer

-- | The pieces of each article, in the order in which the codes first came in
-- an accepted scan. An article whose pieces were all taken back stays, with 0
-- pieces, and so keeps its place.
type Basket = [(Item, Integer)]

scanAll :: [Item] -> Till -> [String] -> Till
scanAll _ till [] = till
scanAll prices till (scan : scans) =
  scanAll prices (scanOne prices till scan) scans

-- | A scan that is not accepted changes nothing and counts as not read.
scanOne :: [Item] -> Till -> String -> Till
scanOne prices (Till basket notRead) scan =
  case accepted prices basket scan of
    Just changed -> Till changed notRead
    Nothing -> Till basket (notRead + 1)

-- | The basket after the scan, if the scan has the right form, its code is
-- known, and it takes back no more than is there.
accepted :: [Item] -> Basket -> String -> Maybe Basket
accepted prices basket scan = do
  (scanned, pieces) <- readScan scan
  item <- withCode scanned prices
  change item pieces basket

-- | Adds pieces of an article, or takes them back if the number is negative.
-- 'Nothing' if that is more than is there. A new article goes to the end.
change :: Item -> Integer -> Basket -> Maybe Basket
change item pieces []
  | pieces < 0 = Nothing
  | otherwise = Just [(item, pieces)]
change item pieces ((other, there) : rest)
  | code other /= code item = case change item pieces rest of
      Just changed -> Just ((other, there) : changed)
      Nothing -> Nothing
  | there + pieces < 0 = Nothing
  | otherwise = Just ((other, there + pieces) : rest)

-- | The code and the number of pieces of a scan, which is negative if there
-- is a minus in front: @TEA@, @TEA*12@, @-TEA@, @-TEA*2@. 'Nothing' for any
-- other form. But the code may be any text without a star, since a wrong code
-- is not in any price list.
readScan :: String -> Maybe (String, Integer)
readScan ('-' : text) = case readPieces text of
  Just (scanned, pieces) -> Just (scanned, negate pieces)
  Nothing -> Nothing
readScan text = readPieces text

-- | The same for a scan without the minus. After a star come one to three
-- digits.
readPieces :: String -> Maybe (String, Integer)
readPieces text = case break (== '*') text of
  (scanned, "") -> Just (scanned, 1)
  (scanned, _star : digits)
    | allOf isDigit digits && elem (length digits) [1, 2, 3] ->
        Just (scanned, number 0 digits)
    | otherwise -> Nothing

-- | The number written with the digits, if those before them stand for
-- @before@.
number :: Integer -> String -> Integer
number before [] = before
number before (c : cs) =
  number (10 * before + fromIntegral (ord c - ord '0')) cs

allOf :: (Char -> Bool) -> String -> Bool
allOf ok text = foldr (\c rest -> ok c && rest) True text

-- The receipt

-- | The articles that end above zero, the total, and the scans not read.
printed :: Till -> String
printed (Till basket notRead) =
  articleLines bought ++ totalLine (total bought) ++ notReadLine notRead
  where
    bought = [(item, pieces) | (item, pieces) <- basket, pieces > 0]

articleLines :: Basket -> String
articleLines [] = ""
articleLines ((item, pieces) : rest) =
  articleLine item pieces ++ offerLine item pieces ++ articleLines rest

articleLine :: Item -> Integer -> String
articleLine item pieces =
  filled 16 (take 16 (name item))
  ++ rightIn 4 (decimal pieces)
  ++ rightIn 9 (money (fullAmount item pieces))
  ++ "\n"

-- | Only if pieces are free.
offerLine :: Item -> Integer -> String
offerLine item pieces
  | freePieces item pieces == 0 = ""
  | otherwise =
      filled 20 "  offer"
      ++ rightIn 9 ("-" ++ money (amountOff item pieces))
      ++ "\n"

totalLine :: Integer -> String
totalLine pence = filled 20 "TOTAL" ++ rightIn 9 (money pence) ++ "\n"

-- | Only if there are any.
notReadLine :: Integer -> String
notReadLine notRead
  | notRead == 0 = ""
  | otherwise = "Not read: " ++ decimal notRead ++ "\n"

-- Amounts, in pence

-- | The price of one piece: a negative one counts as zero.
pricePaid :: Item -> Integer
pricePaid item = max 0 (price item)

-- | The amount before the offer.
fullAmount :: Item -> Integer -> Integer
fullAmount item pieces = pieces * pricePaid item

-- | One of each full @every@ pieces; below 2 there is no offer.
freePieces :: Item -> Integer -> Integer
freePieces item pieces
  | every item < 2 = 0
  | otherwise = div pieces (every item)

amountOff :: Item -> Integer -> Integer
amountOff item pieces = freePieces item pieces * pricePaid item

total :: Basket -> Integer
total [] = 0
total ((item, pieces) : rest) =
  fullAmount item pieces - amountOff item pieces + total rest

-- Layout

-- | Filled with spaces on the right; a wider text stays as it is.
filled :: Int -> String -> String
filled width text = text ++ spaces (width - length text)

-- | Right-aligned; a wider text stays as it is and pushes the line out.
rightIn :: Int -> String -> String
rightIn width text = spaces (width - length text) ++ text

-- | None if the number is negative.
spaces :: Int -> String
spaces n = [' ' | _ <- [1 .. n]]

-- | Pence as pounds, like 9.60, for an amount that is not negative.
money :: Integer -> String
money pence =
  decimal (div pence 100)
  ++ "."
  ++ [digit (div (mod pence 100) 10), digit (mod pence 10)]

-- | A number that is not negative, in decimal digits.
decimal :: Integer -> String
decimal n
  | n < 10 = [digit n]
  | otherwise = decimal (div n 10) ++ [digit (mod n 10)]

-- | The digit for a number from 0 to 9.
digit :: Integer -> Char
digit n = case n of
  0 -> '0'
  1 -> '1'
  2 -> '2'
  3 -> '3'
  4 -> '4'
  5 -> '5'
  6 -> '6'
  7 -> '7'
  8 -> '8'
  _ -> '9'
