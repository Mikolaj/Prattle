{-# LANGUAGE GHC2024 #-}
-- | What the customer probably wants. All lengths are whole numbers of
-- sixty-fourths of an inch.
module CutPlan (cutPlan) where

import Data.Char (isDigit)
import Data.List (intercalate, sortBy)
import Data.Ord (Down (Down), comparing)

cutPlan :: String -> String -> [String] -> Either String [String]
cutPlan boardText cutText pieceTexts = do
  board <- positive boardText
  cut <- maybe (cannotRead cutText) Right (reading cutText)
  pieces <- traverse (piece board) pieceTexts
  Right (zipWith boardLine [1 ..] (foldl (place board cut) [] (sortBy (comparing Down) pieces)))

-- | The pieces on a board, the last one first, and what is left of it.
type Board = ([Integer], Integer)

place :: Integer -> Integer -> [Board] -> Integer -> [Board]
place board cut boards p = case break (\(_, left) -> left >= cut + p) boards of
  (before, (ps, left) : after) -> before ++ (p : ps, left - cut - p) : after
  (_, []) -> boards ++ [([p], board - p)]

boardLine :: Integer -> Board -> String
boardLine i (ps, left) =
  "Board " ++ show i ++ ": " ++ intercalate ", " (map written (reverse ps)) ++ "; left " ++ written left

written :: Integer -> String
written n
  | rest == 0 = show inches
  | inches == 0 = over
  | otherwise = show inches ++ " " ++ over
  where
    (inches, rest) = n `divMod` 64
    g = gcd rest 64
    over = show (rest `div` g) ++ "/" ++ show (64 `div` g)

cannotRead :: String -> Either String a
cannotRead text = Left ("cannot read: " ++ text)

positive :: String -> Either String Integer
positive text = case reading text of
  Just l | l > 0 -> Right l
  _ -> cannotRead text

piece :: Integer -> String -> Either String Integer
piece board text = do
  l <- positive text
  if l > board then Left ("too long: " ++ text) else Right l

reading :: String -> Maybe Integer
reading "0" = Just 0
reading text = case break (== ' ') text of
  (w, _ : f) -> (\n p -> 64 * n + p) <$> numeral w <*> fraction f
  (w, []) | elem '/' w -> fraction w
          | otherwise -> (64 *) <$> numeral w

fraction :: String -> Maybe Integer
fraction text = case break (== '/') text of
  (a, _ : b) -> do
    top <- numeral a
    bottom <- numeral b
    if top < bottom && elem bottom tape then Just (top * (64 `div` bottom)) else Nothing
  _ -> Nothing

-- | The possible denominators.
tape :: [Integer]
tape = [2, 4, 8, 16, 32, 64]

-- | A whole number from 1, without a leading 0.
numeral :: String -> Maybe Integer
numeral text = case text of
  c : _ | c /= '0', all isDigit text -> Just (read text)
  _ -> Nothing
