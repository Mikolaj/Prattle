-- | The score of a cribbage hand, as the customer probably wants it.
module Cribbage (cribScore) where

import Data.List (elemIndex, intercalate, subsequences)
import Data.Maybe (isNothing, mapMaybe)

data Card = Card {rank :: Int, suit :: Char}
  deriving (Eq)

-- | Takes whether it is the crib, and the text with four hand cards and the
-- card turned up. Returns the points and their parts, or what is wrong.
cribScore :: Bool -> String -> String
cribScore crib text
  | length ws /= 5 = "need five cards"
  | w : _ <- filter (isNothing . readCard) ws = "no such card: " ++ w
  | w : _ <- repeated ws = "twice: " ++ w
  | otherwise = answer (scores crib (cardsOf (take 4 ws)) (cardsOf (drop 4 ws)))
  where
    ws = words text
    cardsOf = mapMaybe readCard

readCard :: String -> Maybe Card
readCard [r, s]
  | Just k <- elemIndex r "A23456789TJQK", s `elem` "HDCS" = Just (Card (k + 1) s)
readCard _ = Nothing

-- The words that repeat an earlier one, in the order of the text.
repeated :: [String] -> [String]
repeated ws = [w | (i, w) <- zip [0 ..] ws, w `elem` take i ws]

answer :: [(Int, String)] -> String
answer points
  | null parts = "0"
  | otherwise =
      show (sum (map fst parts)) ++ " = "
        ++ intercalate " + " [show n ++ " " ++ name | (n, name) <- parts]
  where
    parts = filter ((> 0) . fst) points

scores :: Bool -> [Card] -> [Card] -> [(Int, String)]
scores crib hand up =
  [ (fifteens cards, "fifteens")
  , (pairs cards, "pairs")
  , (runs cards, "runs")
  , (flush crib hand up, "flush")
  , (nobs hand up, "nobs")
  ]
  where
    cards = hand ++ up

fifteens :: [Card] -> Int
fifteens cards =
  2 * length (filter ((== 15) . sum) (subsequences (map (min 10 . rank) cards)))

pairs :: [Card] -> Int
pairs cards = sum [count (rank c) cards - 1 | c <- cards]

count :: Int -> [Card] -> Int
count r cards = length (filter ((== r) . rank) cards)

runs :: [Card] -> Int
runs cards =
  sum
    [ length row * product (map (`count` cards) row)
    | low <- [1 .. 11]
    , high <- [low + 2 .. 13]
    , let row = [low .. high]
    , all there row
    , not (there (low - 1))
    , not (there (high + 1))
    ]
  where
    there r = count r cards > 0

flush :: Bool -> [Card] -> [Card] -> Int
flush crib hand up = case map suit hand of
  [a, b, c, d]
    | all (== a) [b, c, d] ->
        if map suit up == [a] then 5 else if crib then 0 else 4
  _ -> 0

nobs :: [Card] -> [Card] -> Int
nobs hand up = length [() | c <- up, Card 11 (suit c) `elem` hand]
