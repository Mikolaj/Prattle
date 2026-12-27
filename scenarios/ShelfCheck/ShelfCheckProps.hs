-- | What `shelfCheck` is for: our volunteers read the labels of a shelf from
-- left to right, and it tells them which books to lift out, as few as
-- possible, and after which book each of them belongs. A label that is not
-- written as it should be is reported, so that it gets a new one.
-- free: whether a volume 0, or a volume with leading zeros such as v.02, is a correct label
-- free: whether a volume with decimals, such as v.2.5, is a correct label; if it is, it is ordered by its value as a number
-- free: how long the answer for a very long shelf takes
module ShelfCheckProps where

import Numeric.Natural (Natural)
import Say
import ShelfCheck (shelfCheck)

-- ---- writing labels

digit :: Natural -> Char
digit n = toEnum (fromEnum '0' + fromIntegral (n `mod` 10))

digits :: Natural -> String
digits n = if n < 10 then [digit n] else digits (n `div` 10) ++ [digit n]

-- The last three digits of a number, with zeros in front.
three :: Natural -> String
three n = [digit (n `div` 100), digit (n `div` 10), digit n]

point :: [Natural] -> String
point ds = if null ds then "" else "." ++ map digit ds

letter :: Natural -> Char
letter n = toEnum (fromEnum 'A' + fromIntegral (n `mod` 26))

word :: (Natural, [Natural]) -> String
word (x, xs) = letter x : map letter xs

-- Volumes are counted from 1 here, since volume 0 is left open.
volume :: Maybe Natural -> String
volume Nothing = ""
volume (Just v) = " v." ++ digits (v + 1)

-- ---- two books: which of them comes first

-- Two books in order give no line. Otherwise the left one is kept, and the
-- right one belongs in front of it.
twoBooks :: Bool -> String -> String -> Say
twoBooks ok a b =
  is (shelfCheck [a, b] == (if ok then [] else ["2 " ++ b ++ ": first"]))

-- The digits after the point without trailing zeros. The order of these as
-- texts is the order of the decimals.
worth :: [Natural] -> String
worth ds = reverse (dropWhile (== '0') (reverse (map digit ds)))

-- Books are ordered by the value of the number as a decimal, so 823.9 comes
-- before 823.914, and 510 is the same as 510.0. The letters, B before A here,
-- count only when the numbers are the same.
p_decimals :: Natural -> [Natural] -> [Natural] -> Say
p_decimals n xs ys =
  twoBooks (worth xs < worth ys)
    (three n ++ point xs ++ " B")
    (three n ++ point ys ++ " A")

-- With the same number, written in two ways, books are ordered by the letters
-- as in a dictionary, so OL comes before OLI. The volume, which only the first
-- book has, counts only when the letters are the same.
p_letters :: (Natural, [Natural]) -> (Natural, [Natural]) -> Say
p_letters x y =
  twoBooks (word x < word y)
    ("510.0 " ++ word x ++ " v.2")
    ("510 " ++ word y)

count :: Maybe (Natural, Natural) -> Maybe Natural
count Nothing = Nothing
count (Just (tens, ones)) = Just (10 * tens + ones)

-- With the same number and letters, books are ordered by the volume as a
-- number, so v.2 comes before v.10, and a book without a volume comes before
-- any with one (as Nothing comes before any Just). Two books that are equal in
-- all this are in order.
p_volumes :: Maybe (Natural, Natural) -> Maybe (Natural, Natural) -> Say
p_volumes u v =
  twoBooks (count u <= count v)
    ("510 KNU" ++ volume (count u))
    ("510.0 KNU" ++ volume (count v))

-- ---- one label: whether it is written correctly

alone :: (String, Bool) -> Say
alone (text, right) =
  is (shelfCheck [text]
      == (if right then [] else ["1 " ++ text ++ ": relabel"]))

-- Three digits, digits after a point, one space, at least one letter, only
-- letters from A to Z, digits after the "v." and no other character after them:
-- a label that misses any of these gets "relabel", and the others do not.
p_labels :: [Natural] -> Char -> Say
p_labels ds c = each
  [ (map digit ds ++ " KNU", length ds == 3)
  , ("510." ++ map digit ds ++ " KNU", not (null ds))
  , ("510" ++ map (const ' ') ds ++ "KNU", length ds == 1)
  , ("510 " ++ map letter ds, not (null ds))
  , ("510 KNU v." ++ map (\d -> digit (1 + d `mod` 9)) ds, not (null ds))
  , ("510 K" ++ [c], c >= 'A' && c <= 'Z')
  , ("510" ++ [c] ++ "5 KNU", c == '.')
  , ("510 KNU v.2" ++ [c], c >= '0' && c <= '9')
  ]
  alone

-- A correct label from its parts: number and decimals, letters, volume. The 167
-- only spreads small numbers over all three digits; every number is reached.
written :: (Natural, [Natural]) -> (Natural, [Natural]) -> Maybe (Natural, Natural) -> String
written a b v = number a ++ " " ++ word b ++ volume (count v)

number :: (Natural, [Natural]) -> String
number (n, ds) = three (167 * n) ++ point ds

-- A label that has the right form does not get "relabel", whatever its digits,
-- decimals, letters and volume, also when it has both decimals and a volume.
p_rightLabel :: (Natural, [Natural]) -> (Natural, [Natural]) -> Maybe (Natural, Natural) -> Say
p_rightLabel a b v = alone (written a b v, True)

-- A label that departs from the form gets "relabel". Such labels are: a correct
-- label with an extra blank at any place or with a blank missing, with a digit
-- too many or too few in front, without its letters or with its parts in
-- another order, with the volume, the point or the letters written in another
-- way or with more after them; the empty text; and any text that has a blank
-- at an end or, at any place, a character that no correct label has. It leaves
-- open whether a volume with decimals is wrong, since the wish says "a volume
-- number" and not that it is a whole one; what holds for such a label is in
-- p_decimalVolume.
p_wrongLabel :: Char -> String -> (Natural, [Natural]) -> (Natural, [Natural]) -> Say
p_wrongLabel c x a b = each (wrongs c x a b) (\y -> alone (y, False))

-- Each of these is wrong, whatever c, x, a and b are.
wrongs :: Char -> String -> (Natural, [Natural]) -> (Natural, [Natural]) -> [String]
wrongs c x a b =
  map (book ++) [" v", " v2", " v.", "v.2", " V.2", " vol.2", " v.-2", " v.2.", " v.2 v.3", " v.2 " ++ x, " 2", "2", "a", " " ++ word b]
    ++ map (number a ++) ["", " ", word b, " v.2", "  v.2", ". " ++ word b, ".5.5 " ++ word b, ",5 " ++ word b]
    ++ ["", word b ++ " " ++ number a, '1' : book, drop 1 book, '.' : book, ' ' : x, x ++ " "]
    ++ concat [addedTo book ' ', addedTo (book ++ " v.2") ' ', addedTo (book ++ " v.2") (strange c), addedTo x (strange c)]
  where
    book :: String
    book = number a ++ " " ++ word b

-- The text with this character added, once for each place.
addedTo :: String -> Char -> [String]
addedTo t c = [take i t ++ [c] ++ drop i t | i <- [0 .. length t]]

-- This character, or another one if a correct label may have this one.
strange :: Char -> Char
strange c
  | (c >= '0' && c <= '9') || c == '.' || c == ' ' = '-'
  | (c >= 'A' && c <= 'Z') || c == 'v' = 'a'
  | otherwise = c

-- A label with decimals in the volume, such as v.2.5, is either accepted or
-- gets "relabel", and it is the same on a shelf with another book as when it is
-- the only one. If it is accepted, the two books are ordered by their volumes
-- as numbers: v.2.5 after v.2 and before v.3, and v.2.10 before v.2.9. If it
-- gets "relabel", it does not count in the order.
p_decimalVolume :: Bool -> (Natural, (Natural, [Natural])) -> (Natural, [Natural]) -> Say
p_decimalVolume swap (n, (d, ds)) b =
  if swap then volumePair b (n, d : ds) else volumePair (n, d : ds) b

volumePair :: (Natural, [Natural]) -> (Natural, [Natural]) -> Say
volumePair (n, ds) (m, es) =
  alone (s, taken s) /\ alone (t, taken t)
    /\ (if taken s && taken t then twoBooks ((n, worth ds) <= (m, worth es)) s t else is (shelfCheck [s, t] == relabels))
  where
    s = "510 KNU" ++ volume (Just n) ++ point ds
    t = "510.0 KNU" ++ volume (Just m) ++ point es
    relabels = [digits i ++ " " ++ u ++ ": relabel" | (i, u) <- [(1, s), (2, t)], not (taken u)]

-- Whether the program accepts this label.
taken :: String -> Bool
taken text = null (shelfCheck [text])

-- ---- a shelf: Nothing is a wrong label, and Just is a book. Its two numbers choose
-- the number and the letters from a list of parts, so that a shelf often has
-- the same number or the same letters twice. After them come whether one more 0
-- is written after the decimals, and the volume.

part :: [(Natural, [Natural])] -> Natural -> (Natural, [Natural])
part parts i = if null parts then (i, []) else parts !! fromIntegral (i `mod` fromIntegral (length parts))

-- Each label of the shelf, and for a correct one its rank: the three digits and
-- the decimals, the letters, the volume. Books are in order by these ranks.
shelfOf :: [(Natural, [Natural])] -> [Maybe ((Natural, Natural), (Bool, Maybe (Natural, Natural)))] -> [(String, Maybe (String, (String, Maybe Natural)))]
shelfOf _ [] = []
shelfOf parts (Nothing : es) = ("51 KNU", Nothing) : shelfOf parts es
shelfOf parts (Just ((i, j), (zero, v)) : es) =
  (written (n, if zero then ds ++ [0] else ds) (part parts j) v, Just (three (167 * n) ++ worth ds, (word (part parts j), count v)))
    : shelfOf parts es
  where
    (n, ds) = part parts i

-- The shelf with its wrong labels replaced by wrong ones of all kinds.
spoilt :: [String] -> Natural -> [(String, Maybe (String, (String, Maybe Natural)))] -> [(String, Maybe (String, (String, Maybe Natural)))]
spoilt ws m shelf =
  [ if r == Nothing then (ws !! fromIntegral ((17 * m + i) `mod` fromIntegral (length ws)), r) else (text, r)
  | (i, (text, r)) <- zip [1 ..] shelf ]

-- What the line for this place has to say after the label. The left neighbour
-- is the last of all the books that come before this one, by the rank and, for
-- the same rank, by the place.
advice :: [(String, Maybe (String, (String, Maybe Natural)))] -> Natural -> Maybe (String, (String, Maybe Natural)) -> String
advice _ _ Nothing = "relabel"
advice shelf i (Just r) =
  if null ahead then "first" else "after " ++ snd (maximum ahead)
  where
    ahead = [((q, j), text) | (j, (text, Just q)) <- zip [1 ..] shelf, (q, j) < (r, i)]

-- Whether a line of the report begins with this place.
named :: Natural -> [String] -> Bool
named i report = digits i `elem` map (takeWhile (/= ' ')) report

-- The report has a line for every wrong label, whatever is wrong with it and
-- whatever else is on the shelf, and for the lifted books, in the order of
-- the shelf. Each line has the place, counting wrong labels too, the label
-- as it was, and an exact copy of the label of the left neighbour among
-- all books, lifted or not; it has "first" only for a book without a left
-- neighbour. Volumes with decimals are not among the wrong labels here, since
-- the wish leaves open whether they are wrong.
p_lines :: Char -> String -> Natural -> [(Natural, [Natural])] -> [Maybe ((Natural, Natural), (Bool, Maybe (Natural, Natural)))] -> Say
p_lines c x m parts es =
  is (report
      == [ digits i ++ " " ++ text ++ ": " ++ advice shelf i r
         | (i, (text, r)) <- zip [1 ..] shelf
         , r == Nothing || named i report ])
  where
    shelf = spoilt (wrongs c x (part parts m) (part parts (m + 1))) m (shelfOf parts es)
    report = shelfCheck (map fst shelf)

-- The rank and the place of each book with a correct label.
books :: [(String, Maybe (String, (String, Maybe Natural)))] -> [((String, (String, Maybe Natural)), Natural)]
books shelf = [(r, i) | (i, (_, Just r)) <- zip [1 ..] shelf]

-- The books that the report does not name.
kept :: [(String, Maybe (String, (String, Maybe Natural)))] -> [((String, (String, Maybe Natural)), Natural)]
kept shelf = [(r, i) | (r, i) <- books shelf, not (named i report)]
  where
    report = shelfCheck (map fst shelf)

inOrder :: [(String, (String, Maybe Natural))] -> Bool
inOrder (x : y : rest) = x <= y && inOrder (y : rest)
inOrder _ = True

-- The books that are not lifted stand in order: by the three digits and then
-- the decimals, for the same number by the letters, and for the same letters by
-- the volume, with books without a volume first.
p_restInOrder :: [(Natural, [Natural])] -> [Maybe ((Natural, Natural), (Bool, Maybe (Natural, Natural)))] -> Say
p_restInOrder parts es = is (inOrder (map fst (kept (shelfOf parts es))))

-- Another choice of books that stand in order: from left to right, a book is
-- left out for a False, and one that is taken rules out all smaller ones after
-- it. When the list of choices ends, every book that still fits is taken.
pick :: [Bool] -> [((String, (String, Maybe Natural)), Natural)] -> [((String, (String, Maybe Natural)), Natural)]
pick _ [] = []
pick (False : ws) (_ : bs) = pick ws bs
pick ws (b : bs) = b : pick (drop 1 ws) [c | c <- bs, fst b <= fst c]

-- No choice keeps more books in order than the program does. So equal books are
-- not lifted for being equal, and a shelf in order is left as it is.
p_fewest :: [(Natural, [Natural])] -> [Maybe ((Natural, Natural), (Bool, Maybe (Natural, Natural)))] -> [Bool] -> Say
p_fewest parts es ws = is (length (pick ws (books shelf)) <= length (kept shelf))
  where
    shelf = shelfOf parts es

-- If another choice keeps as many books in order as the program does, then
-- the first book from the left that only one of the two keeps is kept by the
-- program.
p_leftKept :: [(Natural, [Natural])] -> [Maybe ((Natural, Natural), (Bool, Maybe (Natural, Natural)))] -> [Bool] -> Say
p_leftKept parts es ws =
  is (length other == length ours) ==> is (map snd ours <= map snd other)
  where
    ours = kept (shelfOf parts es)
    other = pick ws (books (shelfOf parts es))
