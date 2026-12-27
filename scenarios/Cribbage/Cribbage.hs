-- | Counting a cribbage hand, or the crib, together with the turned-up card.
module Cribbage (cribScore) where

import Data.List (elemIndex, inits, intercalate, nub, sort, subsequences, tails)

data Card = Card
  { rank :: Int   -- ace 1, 2 to 9, ten 10, jack 11, queen 12, king 13
  , suit :: Char  -- H, D, C or S
  }
  deriving Eq

-- | The answer for a text of four hand cards and then the turned-up card.
-- True means that the four are the crib.
cribScore :: Bool -> String -> String
cribScore isCrib text = case words text of
  [a, b, c, d, e] -> either id id $ do  -- the complaint or else the score
    hand <- traverse readCard [a, b, c, d]
    up <- readCard e
    refuseTwice [a, b, c, d, e]
    pure (showScore (score isCrib hand up))
  _ -> "need five cards"

-- * Reading the cards, with a complaint on the Left

readCard :: String -> Either String Card
readCard [r, s]
  | Just i <- elemIndex r "A23456789TJQK", s `elem` "HDCS"
  = Right (Card (i + 1) s)
readCard word = Left ("no such card: " ++ word)

refuseTwice :: [String] -> Either String ()
refuseTwice ws =
  case [w | (w, earlier) <- zip ws (inits ws), w `elem` earlier] of
    w : _ -> Left ("twice: " ++ w)
    [] -> Right ()

-- * Scoring

-- | The points of each kind, in the order in which they are shown.
score :: Bool -> [Card] -> Card -> [(Int, String)]
score isCrib hand up =
  [ (fifteens five, "fifteens")
  , (pairs five, "pairs")
  , (runs five, "runs")
  , (flush isCrib hand up, "flush")
  , (nobs hand up, "nobs")
  ]
  where five = hand ++ [up]

-- | 2 for every different set of cards adding up to 15.
fifteens :: [Card] -> Int
fifteens cards =
  2 * length [set | set <- subsequences cards, sum (map value set) == 15]
  where value card = min 10 (rank card)

-- | 2 for every two cards of one rank.
pairs :: [Card] -> Int
pairs cards =
  2 * length [(c, d) | c : later <- tails cards, d <- later, rank c == rank d]

-- | Every set of cards that makes a row of the longest length scores that
-- length. Five cards cannot make two different rows of the longest length.
runs :: [Card] -> Int
runs cards = sum [n | n <- rowLengths, n == maximum rowLengths]
  where
    rowLengths =
      [ length set
      | set <- subsequences cards
      , length set >= 3
      , isRow (sort (map rank set)) ]
    isRow ranks = and (zipWith (\r next -> next == r + 1) ranks (drop 1 ranks))

-- | 5 if all five cards share a suit; 4 if only the hand does, but not in
-- the crib.
flush :: Bool -> [Card] -> Card -> Int
flush isCrib hand up
  | shareSuit (up : hand) = 5
  | shareSuit hand && not isCrib = 4
  | otherwise = 0
  where shareSuit cards = length (nub (map suit cards)) == 1

-- | 1 for the jack of the turned-up card's suit in the hand.
nobs :: [Card] -> Card -> Int
nobs hand up = if Card 11 (suit up) `elem` hand then 1 else 0

-- * Showing the score

showScore :: [(Int, String)] -> String
showScore kinds = case [(n, kind) | (n, kind) <- kinds, n > 0] of
  [] -> "0"
  scoring -> show (sum (map fst scoring)) ++ " = "
    ++ intercalate " + " [show n ++ " " ++ kind | (n, kind) <- scoring]
