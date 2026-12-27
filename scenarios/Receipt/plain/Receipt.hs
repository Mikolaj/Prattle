{-# LANGUAGE GHC2024 #-}
-- | What the customer probably wants.
module Receipt (Item (..), receipt) where

import Data.Char (isAlphaNum, isAscii, isDigit)
import Data.Map.Strict qualified as Map

data Item = Item { code :: String, name :: String, price :: Integer, every :: Integer }
  deriving (Show, Eq)

data Till = Till
  { order :: [String]  -- the codes in the order of their first accepted scans
  , kept :: Map.Map String Integer  -- the pieces of each
  , unread :: Integer
  }

receipt :: [Item] -> [String] -> String
receipt items scans = unlines (concatMap articleLines bought ++ [padded "TOTAL" (money due)] ++ note)
  where
    known = Map.fromListWith (\_ first -> first) [(code i, i) | i <- items, plain (code i)]
    till = foldl (scanned known) (Till [] Map.empty 0) scans
    bought = [(known Map.! c, n) | c <- order till, let n = kept till Map.! c, n > 0]
    due = sum [(n - freeOf i n) * unitPrice i | (i, n) <- bought]
    note = ["Not read: " ++ show (unread till) | unread till > 0]

articleLines :: (Item, Integer) -> [String]
articleLines (i, n) =
  (take 16 (name i ++ repeat ' ') ++ right 4 (show n) ++ right 9 (money (n * unitPrice i)))
    : [padded "  offer" ('-' : money (free * unitPrice i)) | free > 0]
  where
    free = freeOf i n

freeOf :: Item -> Integer -> Integer
freeOf i n = if every i < 2 then 0 else n `div` every i

unitPrice :: Item -> Integer
unitPrice i = max 0 (price i)

scanned :: Map.Map String Item -> Till -> String -> Till
scanned known t s = case readScan s of
  Just (c, n)
    | Map.member c known, let m = Map.findWithDefault 0 c (kept t) + n, m >= 0 ->
        t { order = if Map.member c (kept t) then order t else order t ++ [c]
          , kept = Map.insert c m (kept t) }
  _ -> t { unread = unread t + 1 }

-- | The code and the number of pieces, which is negative if they are taken
-- back.
readScan :: String -> Maybe (String, Integer)
readScan text = case text of
  '-' : rest -> fmap negate <$> forward rest
  _ -> forward text
  where
    forward s = case break (== '*') s of
      (c, []) -> Just (c, 1)
      (c, _ : n) | not (null n), length n <= 3, all isDigit n -> Just (c, read n)
      _ -> Nothing

plain :: String -> Bool
plain c = not (null c) && all (\x -> isAscii x && isAlphaNum x) c

money :: Integer -> String
money n = show (n `div` 100) ++ "." ++ (if cents < 10 then "0" else "") ++ show cents
  where
    cents = n `mod` 100

right :: Int -> String -> String
right w t = replicate (w - length t) ' ' ++ t

padded :: String -> String -> String
padded t amount = take 20 (t ++ repeat ' ') ++ right 9 amount
