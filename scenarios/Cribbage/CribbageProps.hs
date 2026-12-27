-- | What `cribScore` is for: we play cribbage on Thursdays and argue about
-- counting, and it settles the argument.
-- It takes my four hand cards and the card turned up, and says how many points
-- they make and for what, or what is wrong with the text.
-- free: cribScore: whether blanks other than the plain space separate the cards: everything else that Unicode calls white space, which is the tab, the line ends (U+000A to U+000D, U+0085, U+2028, U+2029) and the wide, narrow and non-breaking spaces
module CribbageProps where

import Cribbage (cribScore)
import Say

-- ---- the properties

-- You say "need five cards" when the text has fewer or more than five words,
-- and never when it has five.
-- Extra spaces do not count as words, and a wrong number of words is reported
-- before bad cards and repeated ones.
p_needFive :: Bool -> [Int] -> [Int] -> Say
p_needFive crib gaps ns = is ((answer == "need five cards") == (length ns /= 5))
  where
    answer = cribScore crib (spread gaps (map anyWord ns))

-- However many spaces there are before, between and after the words, the answer
-- is the same as with one space between two words and none around them, for
-- five different cards as well as for any other words.
p_spaces :: Bool -> Bool -> [Int] -> [Int] -> Say
p_spaces crib fiveCards gaps ns = is (cribScore crib (spread gaps ws) == score crib ws)
  where
    ws = if fiveCards then deal (exactly 5 ns) mixed else map anyWord ns

-- Of five words you name the first that is not a card, exactly as it is in the
-- text and whatever characters it has, for example "5H," with its comma.
-- That holds whatever comes after it, and also when a good card before it is
-- there twice.
p_firstBad :: Bool -> Int -> Int -> Maybe String -> [Int] -> Say
p_firstBad crib k b text ns = is (score crib (good ++ [bad] ++ rest) == "no such card: " ++ bad)
  where
    four = exactly 4 ns
    good = map card (take (mod k 5) four)
    bad = maybe (pick b badWords) (noCard b) text
    rest = map anyWord (drop (mod k 5) four)

-- Of five good cards you name the first that repeats an earlier one: in 2D 3H
-- 3H 2D 4S that is 3H and not 2D.
p_firstTwice :: Bool -> Int -> Int -> [Int] -> Say
p_firstTwice crib k j ns = is (score crib (different ++ [again] ++ rest) == "twice: " ++ again)
  where
    four = exactly 4 ns
    different = deal (take (1 + mod k 4) four) deck
    again = pick j different
    rest = map card (drop (1 + mod k 4) four)

-- Five different cards, with any spaces, always get a score: the number in
-- front is the sum of the parts, the parts come in my order, a part that scores
-- nothing is left out, and with no parts the answer is "0".
p_addsUp :: Bool -> Bool -> [Int] -> [Int] -> Say
p_addsUp crib oneSuit gaps ns = is (answer == written (map (points answer) partNames))
  where
    answer = cribScore crib (spread gaps (deal (exactly 5 ns) (if oneSuit then hearts else mixed)))

-- Each set of the five cards that adds up to 15 is worth 2 points.
-- For pairs, each card is worth a point for every other card of its rank, so
-- three alike make 6.
p_fifteensAndPairs :: Bool -> [Int] -> Say
p_fifteensAndPairs crib ns = is (points answer "fifteens" == 2 * times 15 (sums (map value ranks))) /\ is (points answer "pairs" == sum (map (\r -> times r ranks - 1) ranks))
  where
    cards = deal (exactly 5 ns) deck
    answer = score crib cards
    ranks = map rank (concatMap (take 1) cards)

-- For any five cards the answer has a runs part exactly when three neighbouring
-- ranks are among them, wherever these are: 2 3 7 8 9 has one, and Q K A 2 7
-- has none.
p_whenRuns :: Bool -> [Int] -> Say
p_whenRuns crib ns = is ((points (score crib cards) "runs" > 0) == any threeFrom [1 .. 11])
  where
    cards = deal (exactly 5 ns) mixed
    ranks = map rank (concatMap (take 1) cards)
    threeFrom r = elem r ranks && elem (r + 1) ranks && elem (r + 2) ranks

-- I take a row of two to five neighbouring ranks and fill it up to five cards
-- with doubles of its cards or with cards that do not touch the row, for
-- example 7 8 9 with 2 3.
-- In any order this scores the length of the row times the number of ways to
-- pick its cards. A row of two scores nothing, and that includes Q K A and K A
-- 2.
p_runs :: Bool -> Int -> Int -> [Int] -> [Int] -> Say
p_runs crib l s es order = is (points (score crib shuffled) "runs" == wanted)
  where
    len = 2 + mod l 4
    low = mod s (14 - len)
    row = take len (drop low letters)
    -- a row of two leaves three more cards, and these must not make a run
    far = filter (\r -> rank r < low || rank r > low + 1 + len) (if len == 2 then "A3579JK" else letters)
    hand = row ++ map (\e -> letter e (row ++ far)) (exactly (5 - len) es)
    shuffled = deal (exactly 5 order) (suited hand)
    wanted = if len < 3 then 0 else len * product (map (\r -> times (rank r) (map rank hand)) row)

-- For any five cards there is no flush unless all four hand cards, the second
-- and the third too, have one suit, even if the turned-up card would make four.
-- When all four share a suit, the flush is worth 5 if the turned-up card has
-- that suit too, and otherwise 4 in the hand and nothing in the crib.
p_flush :: Bool -> Int -> [Int] -> [(Int, Int)] -> Int -> Say
p_flush crib s ns changes t = is (points (score crib (hand ++ [up])) "flush" == wanted)
  where
    hand = changed changes (deal (exactly 4 ns) (map (inSuit (letter s "HDCS")) hearts))
    up = pick t (without hand)
    suits = concatMap (drop 1) hand
    wanted = if not (alike suits) then 0 else if alike (suits ++ drop 1 up) then 5 else if crib then 0 else 4

-- Nobs is 1 when the jack of the turned-up card's suit is among the first four
-- cards, and otherwise nothing: a turned-up jack does not count.
p_nobs :: Bool -> [Int] -> Say
p_nobs crib ns = is (points (score crib cards) "nobs" == (if elem ('J' : suit) (take 4 cards) then 1 else 0))
  where
    cards = deal (exactly 5 ns) deck
    suit = drop 1 (concat (drop 4 cards))

-- ---- making cards and texts from numbers

-- The ranks from the lowest to the highest.
letters :: String
letters = "A23456789TJQK"

-- All 52 cards, the four of a rank together, so that small numbers often pick
-- pairs, jacks and fives.
deck :: [String]
deck = concatMap (\r -> map (\s -> [r, s]) "HDCS") "J546TQ3K29A78"

-- All 52 cards again, with both rank and suit changing from each card to the
-- next.
mixed :: [String]
mixed = zipWith (\r s -> [r, s]) (concat (replicate 4 letters)) (concat (replicate 13 "HDCS"))

hearts :: [String]
hearts = map (\r -> [r, 'H']) letters

badWords :: [String]
badWords = ["5H,", "5H,5D", "1H", "10H", "5h", "tS", "H5", "5", "S", "5HD", "0C", "JJ", "XH", "5X", "ks", "?"]

card :: Int -> String
card n = pick n deck

-- A good card or a bad one.
anyWord :: Int -> String
anyWord n = pick n (badWords ++ deck)

-- A word that is not a card, made from a text: the characters of the text
-- without the blanks, as they are or put before or after a card.
-- Blanks are all characters at which `words` splits, and the line ends U+0085,
-- U+2028 and U+2029, at which it does not.
-- If the result happens to be a card, or is empty, it is replaced by one of the
-- bad words.
noCard :: Int -> String -> String
noCard b text = if word == "" || elem word deck then pick b badWords else word
  where
    signs = filter (`notElem` "\133\8232\8233") (concat (words text))
    word = case mod b 3 of
      0 -> signs
      1 -> signs ++ card b
      _ -> card b ++ signs

pick :: Int -> [String] -> String
pick n pile = pile !! mod n (length pile)

letter :: Int -> String -> Char
letter n cs = cs !! mod n (length cs)

-- One card for each number, taken out of the pile and not put back, so all are
-- different.
deal :: [Int] -> [String] -> [String]
deal [] _ = []
deal _ [] = []
deal (n : ns) pile = pick n pile : deal ns (take k pile ++ drop (k + 1) pile)
  where
    k = mod n (length pile)

alike :: String -> Bool
alike cs = all (== letter 0 cs) cs

-- All cards except these.
without :: [String] -> [String]
without cards = filter (`notElem` cards) deck

-- Each pair replaces a card of the hand: the first number gives its place, the
-- second the new card.
-- With enough pairs any hand can come out, and all its cards are different.
changed :: [(Int, Int)] -> [String] -> [String]
changed [] cards = cards
changed ((n, i) : more) cards = changed more (take k cards ++ [pick i (without cards)] ++ drop (k + 1) cards)
  where
    k = mod n 4

-- The first n numbers, with zeros added where the list is too short.
exactly :: Int -> [Int] -> [Int]
exactly n ns = take n (ns ++ replicate n 0)

-- A card of each of these ranks; cards of the same rank have different suits.
suited :: String -> [String]
suited [] = []
suited (r : rs) = [r, letter (length (filter (== r) rs)) "HDCS"] : suited rs

inSuit :: Char -> String -> String
inSuit s c = take 1 c ++ [s]

-- The words with one to ten spaces between them, and perhaps some at both ends.
spread :: [Int] -> [String] -> String
spread [] ws = unwords ws
spread (g : _) [] = replicate (mod g 10) ' '
spread (g : gs) (w : ws) = replicate (mod g 10) ' ' ++ w ++ " " ++ spread gs ws

score :: Bool -> [String] -> String
score crib cards = cribScore crib (unwords cards)

-- ---- what cards are worth

-- Ace 1, two 2, and so on to king 13.
rank :: Char -> Int
rank r = 1 + length (takeWhile (/= r) letters)

value :: Int -> Int
value r = min 10 r

times :: Int -> [Int] -> Int
times n ns = length (filter (== n) ns)

-- The sum of each set that can be picked from these numbers.
sums :: [Int] -> [Int]
sums [] = [0]
sums (n : ns) = sums ns ++ map (n +) (sums ns)

-- ---- reading and writing an answer

partNames :: [String]
partNames = ["fifteens", "pairs", "runs", "flush", "nobs"]

-- The number in front of this name in the answer, or 0 if the name is not
-- there.
points :: String -> String -> Int
points answer name = pointsIn name (words answer)

pointsIn :: String -> [String] -> Int
pointsIn name (n : w : ws) = if w == name then number 0 n else pointsIn name (w : ws)
pointsIn _ _ = 0

-- The number n continued with these digits.
number :: Int -> String -> Int
number n [] = n
number n (c : cs) = number (10 * n + length (takeWhile (/= c) "0123456789")) cs

digits :: Int -> String
digits n = if n < 10 then take 1 (drop n "0123456789") else digits (div n 10) ++ digits (mod n 10)

-- The answer that gives these points for the names, in their order.
written :: [Int] -> String
written ps = if sum ps == 0 then "0" else digits (sum ps) ++ " = " ++ plus (parts ps partNames)

parts :: [Int] -> [String] -> [String]
parts (p : ps) (name : names) = if p == 0 then parts ps names else (digits p ++ " " ++ name) : parts ps names
parts _ _ = []

plus :: [String] -> String
plus [] = ""
plus [p] = p
plus (p : ps) = p ++ " + " ++ plus ps
