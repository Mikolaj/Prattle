-- | Which books of a shelf to move so that the spine labels stand in order.
module ShelfCheck
  ( shelfCheck
    -- * The parts of it, in the order of the wish
  , Spine, Key, Book
  , readShelf, readKey, readNumber, readVolume
  , oneOrMore, withoutFinalZeros, naturalOf
  , runsInOrder, longestRun
  , remark, inOrder, insertBook, leftNeighbour
  , showNatural, showDigit
  ) where

import Control.Monad (guard)
import Data.Char (isAsciiUpper, isDigit, ord)
import Data.List (stripPrefix)
import Numeric.Natural (Natural)

-- | What stands at one place of the shelf: the place, counted from 1,
-- the label, and the key of the label, if the label is a proper one.
type Spine = (Natural, String, Maybe Key)

-- | What the books are ordered by. The derived order compares the fields from
-- the first to the last, and puts 'Nothing' before each 'Just'.
data Key = Key
  { whole    :: String         -- ^ the three digits before the point
  , decimals :: String         -- ^ those after it, without zeros at the end
  , letters  :: String
  , volume   :: Maybe Natural
  }
  deriving (Eq, Ord)

-- | A book with a proper label. Only these take part in the ordering.
data Book = Book
  { place :: Natural
  , label :: String
  , key   :: Key
  }

-- | The remarks on a shelf, given its labels from left to right.
shelfCheck :: [String] -> [String]
shelfCheck labels = [line | Just line <- map (remark kept ordered) shelf]
  where
    shelf   = readShelf 1 labels
    books   = [Book n text k | (n, text, Just k) <- shelf]
    kept    = longestRun (runsInOrder books)
    ordered = inOrder books

-- Reading the labels

-- | The spines with these labels, the first of them at the given place.
readShelf :: Natural -> [String] -> [Spine]
readShelf _ []              = []
readShelf n (text : labels) = (n, text, readKey text) : readShelf (n + 1) labels

-- | The key of a label: a Dewey number, one space, one or more capitals, and
-- perhaps a volume. 'Nothing' for any other label.
readKey :: String -> Maybe Key
readKey text = do
  let (numberPart, afterNumber)  = break (== ' ') text
      (letterPart, afterLetters) = break (== ' ') (drop 1 afterNumber)
  (threeDigits, moreDigits) <- readNumber numberPart
  guard (oneOrMore isAsciiUpper letterPart)
  volumeNumber <- readVolume afterLetters
  Just Key { whole = threeDigits, decimals = moreDigits
           , letters = letterPart, volume = volumeNumber }

-- | A Dewey number: three digits, and perhaps a point and more digits.
-- Without the zeros at the end of the decimals, equal numbers have equal
-- digits, and the order of the numbers is the dictionary order of the digits.
readNumber :: String -> Maybe (String, String)
readNumber (a : b : c : rest)
  | isDigit a, isDigit b, isDigit c = case rest of
      "" -> Just ([a, b, c], "")
      '.' : more | oneOrMore isDigit more ->
        Just ([a, b, c], withoutFinalZeros more)
      _ -> Nothing
readNumber _ = Nothing

-- | What may follow the letters: nothing, for which the result is @Just
-- Nothing@, or \" v.\" and a volume number.
readVolume :: String -> Maybe (Maybe Natural)
readVolume "" = Just Nothing
readVolume text = case stripPrefix " v." text of
  Just number | oneOrMore isDigit number -> Just (Just (naturalOf 0 number))
  _ -> Nothing

-- | Is the text one or more characters, all of this kind?
oneOrMore :: (Char -> Bool) -> String -> Bool
oneOrMore kind text = text /= "" && foldr (\c rest -> kind c && rest) True text

withoutFinalZeros :: String -> String
withoutFinalZeros digits = reverse (dropWhile (== '0') (reverse digits))

-- | The number that the digits stand for, where @n@ is the number formed by the
-- digits to the left of them, 0 if there are none.
naturalOf :: Natural -> String -> Natural
naturalOf n (c : digits)
  | isDigit c = naturalOf (10 * n + fromIntegral (ord c - ord '0')) digits
naturalOf n _ = n

-- Choosing the books that stay

-- | For each book, from left to right, the books to keep if it is the first
-- one kept: as many as possible that stand in order.
runsInOrder :: [Book] -> [[Book]]
runsInOrder [] = []
runsInOrder (book : right) = (book : longestRun fitting) : runs
  where
    runs    = runsInOrder right
    fitting = [run | run@(next : _) <- runs, key book <= key next]

-- | The longest run. Of equally long ones it is the first, whose first book
-- stands farthest to the left: the wish says to keep that one.
longestRun :: [[Book]] -> [Book]
longestRun [] = []
longestRun (run : runs) = if length run >= length best then run else best
  where
    best = longestRun runs

-- Reporting

-- | The line about one spine, if it needs one, given the books that are kept
-- and all books in order.
remark :: [Book] -> [Book] -> Spine -> Maybe String
remark kept ordered (n, text, reading) = case reading of
  Nothing -> Just (start ++ "relabel")
  Just _
    | elem n [place book | book <- kept] -> Nothing
    | otherwise -> case leftNeighbour n ordered of
        Nothing   -> Just (start ++ "first")
        Just left -> Just (start ++ "after " ++ label left)
  where
    start = showNatural n ++ " " ++ text ++ ": "

-- | The books sorted by their keys; equal ones stay in the order in which they
-- stood.
inOrder :: [Book] -> [Book]
inOrder []             = []
inOrder (book : books) = insertBook book (inOrder books)

-- | Put a book into a sorted row, to the left of those equal to it.
insertBook :: Book -> [Book] -> [Book]
insertBook book (first : others)
  | key first < key book = first : insertBook book others
insertBook book row = book : row

-- | The book just to the left of the one that came from place @n@.
leftNeighbour :: Natural -> [Book] -> Maybe Book
leftNeighbour n (left : book : others)
  | place book == n = Just left
  | otherwise       = leftNeighbour n (book : others)
leftNeighbour _ _ = Nothing

-- | The number in decimal digits, as 'show' writes it.
showNatural :: Natural -> String
showNatural n
  | n < 10    = [showDigit n]
  | otherwise = showNatural (div n 10) ++ [showDigit (mod n 10)]

-- | The digit for a number below 10.
showDigit :: Natural -> Char
showDigit n = case n of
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
