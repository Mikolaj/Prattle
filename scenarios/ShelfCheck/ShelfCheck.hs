-- | Which books of a shelf to move, and where to, so that it is in order.
module ShelfCheck (shelfCheck) where

import Data.Char (isAsciiUpper, isDigit)
import Data.List (dropWhileEnd, sortOn)
import Data.Map.Strict qualified as Map
import Data.Maybe (listToMaybe)
import Text.ParserCombinators.ReadP
  (ReadP, char, count, munch1, option, readP_to_S, satisfy, string)

-- | A book whose label is well formed.
data Book = Book
  { place :: Int  -- ^ counted from 1, with the ill-formed labels included
  , label :: String  -- ^ exactly as on the spine
  , key :: Key
  }

-- | The key by which books are ordered. The derived 'Ord' compares the fields
-- from the first to the last, and 'Nothing' comes before any 'Just'.
data Key = Key
  { whole :: String  -- ^ always three digits, so they compare as a number
  , decimals :: String  -- ^ without trailing zeros, so they compare as decimals
  , letters :: String
  , volume :: Maybe Integer
  }
  deriving (Eq, Ord)

-- | One line for each label that needs action, in shelf order.
shelfCheck :: [String] -> [String]
shelfCheck shelf =
  [ show n ++ " " ++ text ++ ": " ++ Map.findWithDefault "relabel" n target
  | (n, text) <- labels
  , n `notElem` kept
  ]
 where
  labels = zip [1 ..] shelf
  books = [Book n text k | (n, text) <- labels, Just k <- [readKey text]]
  kept = map place (booksToKeep books)

  -- Where each book belongs, by its place; an ill-formed label has no
  -- entry. The sort is stable, so equal books keep their order.
  sorted = sortOn key books
  target = Map.fromList
    (zip (map place sorted) ("first" : map (("after " ++) . label) sorted))

-- | The key of a label, or 'Nothing' if the label is ill-formed: the parser
-- must consume all of it.
readKey :: String -> Maybe Key
readKey text = listToMaybe [k | (k, "") <- readP_to_S keyParser text]

keyParser :: ReadP Key
keyParser = do
  threeDigits <- count 3 (satisfy isDigit)
  moreDigits <- option "" (char '.' *> digits)
  _ <- char ' '
  capitals <- munch1 isAsciiUpper
  number <- option Nothing (Just . read <$> (string " v." *> digits))
  pure Key
    { whole = threeDigits
    , decimals = dropWhileEnd (== '0') moreDigits
    , letters = capitals
    , volume = number
    }
 where
  digits = munch1 isDigit

-- | The largest choice of books that already stand in order, equal ones being
-- in order either way. Of several such choices, it is the one that keeps the
-- first book on which they differ.
booksToKeep :: [Book] -> [Book]
booksToKeep = longest . choices
 where
  -- For each book, from the left, the best choice that has it as the first book
  -- kept: the rest is the best choice among the later ones whose first book may
  -- stand after it.
  choices :: [Book] -> [[Book]]
  choices [] = []
  choices (book : rest) = (book : longest fitting) : later
   where
    later = choices rest
    fitting = [choice | choice@(next : _) <- later, key book <= key next]

  -- The first of the longest lists, which is the one that starts furthest to
  -- the left; the empty list if there are none.
  longest :: [[Book]] -> [Book]
  longest = foldr (\xs ys -> if length xs >= length ys then xs else ys) []
