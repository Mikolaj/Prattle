-- | Counting a cribbage hand: four hand cards and the card turned up.
module Cribbage
  ( cribScore
    -- * The parts of the count
  , Card (..), readCard, firstRepeated, breakdown
  , fifteenPoints, pairPoints, runPoints, waysToRun, flushPoints, nobsPoints
  , value, oneSuit
    -- * The answer as text
  , answer, joinedByPlus, digits, digit
    -- * General helpers
  , wordsOf, isBlank, setsOf, ascending, sumOf
  ) where

-- | The count of the five cards in the text, or what is wrong with the text.
-- The flag says whether the four hand cards are the crib.
cribScore :: Bool -> String -> String
cribScore inCrib text = case ws of
  [_, _, _, _, _]
    | bad : _ <- [w | w <- ws, readCard w == Nothing] -> "no such card: " ++ bad
    | Just again <- firstRepeated [] ws -> "twice: " ++ again
    -- By now each of the five words is a card, so this always matches.
    | [a, b, c, d, up] <- cards -> answer (breakdown inCrib [a, b, c, d] up)
  _ -> "need five cards"
  where
    ws = wordsOf text
    cards = [card | Just card <- map readCard ws]

-- | The rank runs from 1 for the ace to 13 for the king;
-- the suit is one of the letters H, D, C and S.
data Card = Card { rank :: Int, suit :: Char }
  deriving Eq

readCard :: String -> Maybe Card
readCard [r, s]
  | Just n <- lookup r (zip "A23456789TJQK" [1 .. 13]), elem s "HDCS" =
      Just (Card n s)
readCard _ = Nothing

-- | The first word that repeats an earlier one,
-- given also the words before the list.
firstRepeated :: [String] -> [String] -> Maybe String
firstRepeated _ [] = Nothing
firstRepeated earlier (w : ws)
  | elem w earlier = Just w
  | otherwise = firstRepeated (w : earlier) ws

-- | The points of each kind, also where they are 0, in the order of the answer.
breakdown :: Bool -> [Card] -> Card -> [(Int, String)]
breakdown inCrib hand up =
  [ (fifteenPoints cards, "fifteens")
  , (pairPoints cards, "pairs")
  , (runPoints cards, "runs")
  , (flushPoints inCrib hand up, "flush")
  , (nobsPoints hand up, "nobs") ]
  where
    cards = hand ++ [up]

-- | 2 for every set of cards adding up to 15.
fifteenPoints :: [Card] -> Int
fifteenPoints cards =
  2 * length [set | set <- setsOf [value card | card <- cards], sumOf set == 15]

-- | What a card adds to a fifteen.
value :: Card -> Int
value card = min 10 (rank card)

-- | 2 for every two cards of one rank.
pairPoints :: [Card] -> Int
pairPoints cards =
  2 * length [set | set@[a, b] <- setsOf [rank card | card <- cards], a == b]

-- | The length of the longest run, once for every way to pick its cards.
-- Five cards have no two separate runs of three.
runPoints :: [Card] -> Int
runPoints cards =
  case [n * ways | n <- [5, 4, 3], let ways = waysToRun n ranks, ways > 0] of
    longest : _ -> longest
    [] -> 0
  where
    ranks = ascending [rank card | card <- cards]

-- | The number of ways to pick n neighbouring ranks from an ascending list.
waysToRun :: Int -> [Int] -> Int
waysToRun n ranks =
  length [set | set@(low : _) <- setsOf ranks, set == [low .. low + n - 1]]

-- | 5 if all cards share a suit, 4 if only those of a hand do;
-- the crib has no 4.
flushPoints :: Bool -> [Card] -> Card -> Int
flushPoints inCrib hand up
  | oneSuit (up : hand) = 5
  | oneSuit hand && not inCrib = 4
  | otherwise = 0

oneSuit :: [Card] -> Bool
oneSuit (a : b : rest) = suit a == suit b && oneSuit (b : rest)
oneSuit _ = True

-- | 1 for a jack in the hand with the suit of the turned-up card.
nobsPoints :: [Card] -> Card -> Int
nobsPoints hand up = if elem (Card jack (suit up)) hand then 1 else 0
  where
    jack = 11

-- | For instance "14 = 4 fifteens + 2 pairs + 8 runs",
-- without the kinds that score nothing.
answer :: [(Int, String)] -> String
answer kinds = case [kind | kind@(points, _) <- kinds, points > 0] of
  [] -> "0"
  scoring ->
    digits (sumOf [points | (points, _) <- scoring])
    ++ " = "
    ++ joinedByPlus [digits points ++ " " ++ name | (points, name) <- scoring]

joinedByPlus :: [String] -> String
joinedByPlus [] = ""
joinedByPlus [s] = s
joinedByPlus (s : rest) = s ++ " + " ++ joinedByPlus rest

-- | A number that is not negative, in decimal notation.
digits :: Int -> String
digits n
  | n < 10 = [digit n]
  | otherwise = digits (div n 10) ++ [digit (mod n 10)]

digit :: Int -> Char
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

-- | The words of a text, with any blanks between and around them.
wordsOf :: String -> [String]
wordsOf text = case dropWhile isBlank text of
  "" -> []
  start -> let (word, rest) = break isBlank start in word : wordsOf rest

-- | The space, and the characters from tab to carriage return,
-- which include the line feed.
isBlank :: Char -> Bool
isBlank c = c == ' ' || '\t' <= c && c <= '\r'

-- | All ways to pick some, none or all of the elements, in their order.
setsOf :: [Int] -> [[Int]]
setsOf [] = [[]]
setsOf (x : xs) = [x : set | set <- setsOf xs] ++ setsOf xs

ascending :: [Int] -> [Int]
ascending [] = []
ascending (x : xs) =
  ascending [y | y <- xs, y < x] ++ [x] ++ ascending [y | y <- xs, y >= x]

sumOf :: [Int] -> Int
sumOf xs = foldr (+) 0 xs
