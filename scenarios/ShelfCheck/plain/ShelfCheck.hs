{-# LANGUAGE GHC2024 #-}
-- | Tells which books of a shelf to lift out, as few as possible, and after
-- which book each of them belongs, and which labels to replace.
module ShelfCheck (shelfCheck) where

import Control.Monad (guard)
import Data.Char (isAsciiUpper, isDigit)
import Data.List (dropWhileEnd)
import Data.Maybe (isNothing)

data Label = Label
  { number :: String  -- three digits
  , fraction :: String  -- without the zeros at the end
  , letters :: String
  , volume :: Maybe Integer
  }
  deriving (Eq, Ord)

data Book = Book {label :: Label, place :: Int, text :: String}

shelfCheck :: [String] -> [String]
shelfCheck = check

check :: [String] -> [String]
check shelf =
  [ show i ++ " " ++ t ++ ": " ++ advice
  | (i, t, parsed) <- places
  , Just advice <- [maybe (Just "relabel") (moved . \l -> Book l i t) parsed]
  ]
  where
    places = [(i, t, parse t) | (i, t) <- zip [1 ..] shelf]
    books = [Book l i t | (i, t, Just l) <- places]
    kept = map place (keep books)
    moved b
      | place b `elem` kept = Nothing
      | otherwise = Just (whereTo books b)

-- | The left neighbour of this book when all are in order.
whereTo :: [Book] -> Book -> String
whereTo books b = case [c | c <- books, order c < order b] of
  [] -> "first"
  c : cs -> "after " ++ text (foldl' later c cs)
  where
    order c = (label c, place c)
    later c d = if order c < order d then d else c

-- | The largest choice of books that stand in order; of several such choices,
-- the one that keeps the first book from the left on which they differ.
keep :: [Book] -> [Book]
keep books = go (maximum (0 : map snd runs)) Nothing runs
  where
    runs = foldr longest [] books
    longest b rs = (b, 1 + maximum (0 : [n | (c, n) <- rs, b `before` c])) : rs
    before b c = label b <= label c
    go :: Int -> Maybe Book -> [(Book, Int)] -> [Book]
    go _ _ [] = []
    go n lastOne ((b, m) : rs)
      | m == n && (isNothing lastOne || any (`before` b) lastOne) =
          b : go (n - 1) (Just b) rs
      | otherwise = go n lastOne rs

parse :: String -> Maybe Label
parse s = do
  let (n, rest) = splitAt 3 s
  guard (length n == 3 && all isDigit n)
  (f, rest') <- case rest of
    '.' : r -> let (ds, r') = span isDigit r in (ds, r') <$ guard (ds /= "")
    _ -> Just ("", rest)
  ' ' : r <- Just rest'
  let (ls, end) = span isAsciiUpper r
  guard (ls /= "")
  v <- case end of
    "" -> Just Nothing
    ' ' : 'v' : '.' : ds -> Just (read ds) <$ guard (ds /= "" && all isDigit ds)
    _ -> Nothing
  pure (Label n (dropWhileEnd (== '0') f) ls v)
