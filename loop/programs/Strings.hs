{-# LANGUAGE GHC2024 #-}
-- | Characters and strings in each position in which a function can have them,
-- one function for each. No type here has an instance that the comparison
-- could use: `Tag` and `Item` have none, and the `==` of `Named` compares
-- only one of its two fields.
module Strings where

import Data.Char (chr, isDigit, ord)
import Numeric.Natural (Natural)

-- ---- one character

-- | Comparisons with other characters, among them the first and the last
-- surrogate, and one that is less than only the characters beyond the first
-- 2^16.
vowel, half, wide :: Char -> Bool
vowel c = c == 'a' || c == 'e' || c == 'i' || c == 'o' || c == 'u' || c == '\252'
half c = '\55296' <= c && c <= '\57343'
wide c = c > '\65535'

-- | A character in a `case`, and as the result.
plain :: Char -> Char
plain c = case c of { '\228' -> 'a'; '\246' -> 'o'; '\128512' -> ')'; _ -> c }

-- | Arithmetic on a character: the last one has no successor, and GHC throws.
after :: Char -> Char
after c = chr (ord c + 1)

value :: Char -> Maybe Int
value c = if isDigit c then Just (ord c - ord '0') else Nothing

-- ---- texts

quoted :: String -> String
quoted s = '"' : s ++ "\"\233\&5"

butLast :: String -> String
butLast s = case s of { [] -> []; [_] -> []; c : cs -> c : butLast cs }

shout :: String -> String
shout s = case s of { [] -> "!"; c : cs -> (if 'a' <= c && c <= 'z' then chr (ord c - 32) else c) : shout cs }

line :: String -> (String, Maybe String)
line s = case s of { [] -> ([], Nothing); '\n' : cs -> ([], Just cs); c : cs -> let (l, rest) = line cs in (c : l, rest) }

-- | A format that few strings have.
minutes :: String -> Maybe Natural
minutes s = case s of
  [a, b, ':', c, d] | all isDigit [a, b, c, d] -> Just (60 * (10 * digit a + digit b) + 10 * digit c + digit d)
  _ -> Nothing

digit :: Char -> Natural
digit c = fromIntegral (ord c - ord '0')

-- | Infinite if the width is not positive, except for the empty string.
cut :: Int -> String -> [String]
cut width s = case splitAt width s of { (piece, []) -> [piece]; (piece, rest) -> piece : cut width rest }

equal :: String -> String -> Bool
equal a b = a == b

-- | Throws at all strings except one: only at that one is there something to
-- compare.
only :: String -> Natural
only s = if s == "TEA" then 7 else errorWithoutStackTrace "unknown"

-- ---- in data types

data Tag = Tag Char Natural | None

data Item = Item { code :: String, price :: Integer }

data Named = Named String Natural
instance Eq Named where Named a _ == Named b _ = a == b

heads :: Tag -> Bool
heads (Tag 'H' _) = True
heads _ = False

item :: String -> [Item] -> Maybe Item
item _ [] = Nothing
item c (i : is) = if code i == c then Just i else item c is

counted :: Named -> Named
counted (Named s n) = Named s (n + 1)

numbered :: String -> Either String Natural
numbered s = if null s then Left "none" else Right 1

-- | At the empty string one part has a value and the other throws.
sized :: String -> (Natural, Char)
sized s = (if null s then 0 else 1, case s of { c : _ -> c; [] -> errorWithoutStackTrace "none" })

pairs :: [(Char, String)] -> [String]
pairs xs = case xs of { [] -> []; (c, s) : rest -> (c : ' ' : s) : pairs rest }

three :: (Char, Natural, String) -> (String, Char)
three (c, n, s) = if n == 0 then ([c], c) else (s, c)

-- ---- as arguments and results of a function that is passed as an argument

allOf :: (Char -> Bool) -> String -> Bool
allOf ok s = case s of { [] -> True; c : cs -> ok c && allOf ok cs }

each :: (Char -> Char) -> String -> String
each f s = case s of { [] -> []; c : cs -> f c : each f cs }
