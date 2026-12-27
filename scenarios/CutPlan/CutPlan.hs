-- | Plans how to cut the pieces of a bookcase from boards of one length.
module CutPlan (cutPlan) where

import Control.Applicative ((<|>))
import Control.Monad (guard)
import Data.Char (isDigit)
import Data.List (intercalate, isPrefixOf, sortOn)
import Data.Ord (Down (Down))
import Data.Ratio (denominator, numerator, (%))
import Text.Read (readMaybe)

-- | A length in inches, exact.
type Length = Rational

-- | A board with at least one piece on it.
data Board = Board
  { pieces :: [Length]  -- ^ in the order in which they were put there
  , left   :: Length    -- ^ what remains after the last piece
  }

-- | Takes the board length, the width of the cut and the pieces, all as typed,
-- and returns one line per board, or the first error.
cutPlan :: String -> String -> [String] -> Either String [String]
cutPlan boardTyped cutTyped piecesTyped = do
  boardLength <- readLength boardTyped
  cut <- readCut cutTyped
  wanted <- traverse (readPiece boardLength) piecesTyped
  let longestFirst = sortOn Down wanted
      boards = foldl' (place boardLength cut) [] longestFirst
  pure (zipWith boardLine [1 ..] boards)

-- * Placing the pieces

-- | Puts a piece on the first board where it still fits, or on a new board
-- when none has room.
place :: Length -> Length -> [Board] -> Length -> [Board]
place boardLength cut boards piece =
  case break hasRoom boards of
    (before, board : after) -> before ++ add board : after
    (_, []) -> boards ++ [Board [piece] (boardLength - piece)]
 where
  -- There is already a piece on the board, so one cut is needed.
  needed = cut + piece
  hasRoom board = needed <= left board
  add board = Board (pieces board ++ [piece]) (left board - needed)

-- * Reading what was typed

readLength :: String -> Either String Length
readLength typed = maybe (Left ("cannot read: " ++ typed)) Right (parse typed)
 where
  parse text = whole text <|> fraction text <|> wholeAndFraction text

-- | Only the cut may be 0.
readCut :: String -> Either String Length
readCut "0" = Right 0
readCut typed = readLength typed

readPiece :: Length -> String -> Either String Length
readPiece boardLength typed = do
  piece <- readLength typed
  if piece > boardLength then Left ("too long: " ++ typed) else Right piece

-- | Such as 30.
whole :: String -> Maybe Length
whole text = fromInteger <$> number text

-- | Such as 5/8.
fraction :: String -> Maybe Length
fraction text = do
  (aboveText, belowText) <- splitAtFirst '/' text
  above <- number aboveText
  below <- number belowText
  guard (below `elem` [2, 4, 8, 16, 32, 64] && above < below)
  pure (above % below)

-- | Such as 23 5/8, with one space.
wholeAndFraction :: String -> Maybe Length
wholeAndFraction text = do
  (wholeText, fractionText) <- splitAtFirst ' ' text
  (+) <$> whole wholeText <*> fraction fractionText

-- | Digits that do not start with 0, so the number is at least 1.
number :: String -> Maybe Integer
number text = do
  guard (all isDigit text && not ("0" `isPrefixOf` text))
  readMaybe text  -- Nothing for the empty text

-- | The text before and the text after the first such character, if there is
-- one.
splitAtFirst :: Char -> String -> Maybe (String, String)
splitAtFirst separator text =
  case break (== separator) text of
    (before, _ : after) -> Just (before, after)
    (_, []) -> Nothing

-- * Writing the plan

-- | Such as: Board 1: 48, 40 1/2; left 7 3/8
boardLine :: Int -> Board -> String
boardLine n board =
  "Board " ++ show n ++ ": " ++ intercalate ", " (map showLength (pieces board))
    ++ "; left " ++ showLength (left board)

-- | In lowest terms, which a 'Rational' always is; 0 is written as 0.
showLength :: Length -> String
showLength len =
  case properFraction len :: (Integer, Rational) of
    (inches, 0) -> show inches
    (0, part) -> showFraction part
    (inches, part) -> show inches ++ " " ++ showFraction part
 where
  showFraction part = show (numerator part) ++ "/" ++ show (denominator part)
