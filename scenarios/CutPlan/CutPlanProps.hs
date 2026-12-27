-- | What `cutPlan` is for: I type the length of the boards I buy, the width of
-- the saw cut and the pieces I need, and get a line for each board that says
-- what to cut from it and what is left.
-- The longest pieces go first, each on the first board that still has room,
-- with one cut between neighbours. If something that I typed is wrong, I get
-- the first mistake instead.
-- free: blanks before or after a length, as in " 30": it may be refused or read. Blanks are all characters that Unicode counts as white space (U+0009 to U+000D, U+0020, U+0085, U+00A0, U+1680, U+2000 to U+200A, U+2028, U+2029, U+202F, U+205F, U+3000) and no others, so not U+200B, which has no width
-- free: a cut of 0 typed with more than one 0 and nothing else, as in 00: it may be refused or read (but 0/8 is refused as a cut too, since above the line I type at least 1)
module CutPlanProps where

import CutPlan (cutPlan)
import Numeric.Natural (Natural)
import Say

-- ---- Writing. All lengths in this file are numbers of sixty-fourths of an inch.

digit :: Natural -> Char
digit d = toEnum (48 + fromIntegral d)

digits :: Natural -> String
digits n = if n < 10 then [digit n] else digits (n `div` 10) ++ [digit (n `mod` 10)]

-- n / b inches, written with b as the denominator: typed 16 6 is 6/16
typed :: Natural -> Natural -> String
typed b n
  | n `mod` b == 0 = digits (n `div` b)
  | n < b = over
  | otherwise = digits (n `div` b) ++ " " ++ over
  where
    over = digits (n `mod` b) ++ "/" ++ digits b

-- the same, with the numerator and the denominator halved as often as possible
lowest :: Natural -> Natural -> String
lowest b n = if even n && b > 1 then lowest (b `div` 2) (n `div` 2) else typed b n

written :: Natural -> String
written n = lowest 64 n

commas :: [String] -> String
commas [] = ""
commas [x] = x
commas (x : xs) = x ++ ", " ++ commas xs

-- the line for board number i with these pieces and with l left
boardLine :: Natural -> [Natural] -> Natural -> String
boardLine i ps l = "Board " ++ digits i ++ ": " ++ commas (map written ps) ++ "; left " ++ written l

-- ---- What I type.

-- one of 1, 2, 4, 8, 16, 32, 64, so the lengths are in whole inches, halves and
-- so on
step :: Natural -> Natural
step k = 2 ^ (k `mod` 7)

boardLen :: Natural -> Natural -> Natural
boardLen k m = (1 + m) * step k

-- pieces made from any numbers, none of length 0 and none longer than boardLen
-- k m
pieceLens :: Natural -> Natural -> [Natural] -> [Natural]
pieceLens _ _ [] = []
pieceLens k m (p : ps) = (1 + p `mod` (1 + m)) * step k : pieceLens k m ps

plan :: Natural -> Natural -> [Natural] -> Either String [String]
plan board cut ps = cutPlan (written board) (written cut) (map written ps)

-- ---- Reading the lines of an answer.

parts :: Char -> String -> [String]
parts c s = case break (== c) s of
  (a, _ : rest) -> a : parts c rest
  (a, []) -> [a]

worth :: Char -> Natural
worth c = if '0' <= c && c <= '9' then fromIntegral (fromEnum c - 48) else 0

number :: String -> Natural
number s = foldl (\n c -> 10 * n + worth c) 0 s

fraction :: String -> Natural
fraction s = case parts '/' s of
  [a, b] | number b > 0 -> (number a * 64) `div` number b
  _ -> number s * 64

value :: String -> Natural
value s = case parts ' ' s of
  [w, f] -> number w * 64 + fraction f
  _ -> fraction s

-- the pieces that a line names, between the colon and the semicolon
onBoard :: String -> [Natural]
onBoard l = map (\s -> value (drop 1 s)) (parts ',' (takeWhile (/= ';') (drop 1 (dropWhile (/= ':') l))))

-- what a line says is left, after "; left "
leftOn :: String -> Natural
leftOn l = value (drop 7 (dropWhile (/= ';') l))

boards :: Either String [String] -> [[Natural]]
boards (Left _) = []
boards (Right ls) = map onBoard ls

-- ---- The properties.

-- Two pieces that fit on one board with one cut between them go on one board,
-- the longer one first, whichever I typed first.
-- What is left is the rest of the board, without a cut taken off at the end; if
-- they fill the board exactly, they fit and 0 is left.
p_twoThatFit :: Natural -> Natural -> Natural -> Natural -> Natural -> Bool -> Say
p_twoThatFit k cut b d left swap =
  is (plan (long + cut + short + left) cut (if swap then [short, long] else [long, short])
      == Right [boardLine 1 [long, short] left])
  where
    short = (1 + b) * step k
    long = short + d * step k

-- If the board is too short for the two pieces and the cut between them, by as
-- little as 1/64, the shorter piece gets a second board.
-- That holds also where the pieces would fit without the cut.
p_twoThatDoNot :: Natural -> Natural -> Natural -> Natural -> Natural -> Say
p_twoThatDoNot k cut b d t =
  is (plan (long + rest) cut [short, long]
      == Right [boardLine 1 [long] rest, boardLine 2 [short] (d * step k + rest)])
  where
    short = (1 + b) * step k
    long = short + d * step k
    rest = short + cut - 1 - t `mod` (short + cut)

used :: Natural -> [Natural] -> Natural
used _ [] = 0
used _ [p] = p
used cut (p : ps) = p + cut + used cut ps

falling :: [Natural] -> Bool
falling (p : q : ps) = p >= q && falling (q : ps)
falling _ = True

wellCut :: Natural -> Natural -> Natural -> [String] -> Bool
wellCut _ _ _ [] = True
wellCut board cut i (l : ls) =
  l == boardLine i (onBoard l) (leftOn l)
    && falling (onBoard l)
    && used cut (onBoard l) + leftOn l == board
    && wellCut board cut (i + 1) ls

allWell :: Natural -> Natural -> Either String [String] -> Bool
allWell _ _ (Left _) = False
allWell board cut (Right ls) = wellCut board cut 1 ls

-- If nothing is wrong I get lines of exactly my form, numbered 1, 2, 3 and so
-- on, each with its pieces from the longest to the shortest.
-- On every line the pieces, one cut between each two neighbours and what is
-- left add up to the board.
p_everyBoardAddsUp :: Natural -> Natural -> Natural -> [Natural] -> Say
p_everyBoardAddsUp k cut m ps = is (allWell (boardLen k m) cut (plan (boardLen k m) cut (pieceLens k m ps)))

count :: Natural -> [Natural] -> Natural
count _ [] = 0
count x (y : ys) = if x == y then 1 + count x ys else count x ys

-- Every length is on the boards exactly as often as I asked for it: no piece is
-- lost, doubled or made up.
p_everyPieceOnce :: Natural -> Natural -> Natural -> Natural -> [Natural] -> Say
p_everyPieceOnce x k cut m ps =
  is (count (x * step k) (concat (boards (plan (boardLen k m) cut (pieceLens k m ps))))
      == count (x * step k) (pieceLens k m ps))

-- how much of a board is taken by the pieces at least as long as p, each with
-- the cut that follows it
taken :: Natural -> Natural -> [Natural] -> Natural
taken _ _ [] = 0
taken cut p (q : qs) = if q >= p then q + cut + taken cut p qs else taken cut p qs

noRoom :: Natural -> Natural -> [Natural] -> [Natural] -> Bool
noRoom _ _ _ [] = True
noRoom board cut b (p : ps) = taken cut p b + p > board && noRoom board cut b ps

firstFit :: Natural -> Natural -> [[Natural]] -> Bool
firstFit _ _ [] = True
firstFit board cut (b : bs) = noRoom board cut b (concat bs) && firstFit board cut bs

-- A piece is on a later board only if each earlier board had no room for it
-- when its turn came, that is, beside the pieces there that are at least as
-- long.
-- So do not look only at the newest board, and do not look for the tightest
-- one.
p_firstBoardWithRoom :: Natural -> Natural -> Natural -> [Natural] -> Say
p_firstBoardWithRoom k cut m ps = is (firstFit (boardLen k m) cut (boards (plan (boardLen k m) cut (pieceLens k m ps))))

-- I may type any halves, quarters and so on down to sixty-fourths, in lowest
-- terms or not, for the board, the cut and the pieces, and they come back in
-- lowest terms.
-- A piece as long as the board fits, and so do two pieces and a cut that are
-- each a third of the board.
p_anyFraction :: Natural -> Natural -> Say
p_anyFraction k n =
  is (cutPlan text "0" [text] == Right [boardLine 1 [len] 0])
    /\ is (cutPlan (written (3 * len)) text [text, text] == Right [boardLine 1 [len, len] 0])
  where
    text = typed (64 `div` step k) (1 + n)
    len = (1 + n) * step k

-- texts that are not a length, whatever the text s and the numbers n and b
slips :: String -> Natural -> Natural -> [String]
slips s n b =
  [ s ++ "x"
  , ""
  , "0" ++ digits (1 + n)
  , "0 1/" ++ digits b
  , "0/" ++ digits b
  , "01/" ++ digits b
  , "1/0" ++ digits b
  , "1/0"
  , "1/" ++ digits (2 * n + 3)
  , "1/" ++ digits (65 + n)
  , digits (b + n) ++ "/" ++ digits b
  , digits (1 + n) ++ " " ++ digits (b + n) ++ "/" ++ digits b
  , digits (1 + n) ++ "  1/" ++ digits b
  , digits (1 + n) ++ " " ++ digits b
  , digits (1 + n) ++ ".5"
  , "-" ++ digits (1 + n)
  , "/" ++ digits b
  , "1/"
  , "1/" ++ digits b ++ "/" ++ digits b
  , digits (1 + n) ++ " /" ++ digits b
  ]

unread :: String -> Either String [String] -> Bool
unread text answer = answer == Left ("cannot read: " ++ text)

-- this text is refused as a board, as a cut and as a piece
refused :: String -> Say
refused t =
  is (unread t (cutPlan t "1/8" []))
    /\ is (unread t (cutPlan "96" t []))
    /\ is (unread t (cutPlan "96" "1/8" [t]))

-- These texts are refused, and quoted as I typed them, as a board, as a cut
-- (even if I need no pieces) and as a piece: an empty one, one that ends in x,
-- a number that starts with 0, a fraction of 1 or more or with 0 above or below
-- the line, one with a number below the line that is not on my tape, one with
-- a number missing or a second slash, two spaces, two numbers without a slash,
-- a decimal point and a minus. A board or a piece of 0 is refused in the same
-- way.
p_unreadable :: String -> Natural -> Natural -> Say
p_unreadable s n k =
  each (slips s n (64 `div` step k)) refused
    /\ is (unread "0" (cutPlan "0" "1/8" []))
    /\ is (unread "0" (cutPlan "96" "1/8" ["0"]))

-- whether my tape has a fraction with these numbers above and below the line
onTape :: Natural -> Natural -> Bool
onTape above below = elem below [2, 4, 8, 16, 32, 64] && 1 <= above && above < below

-- A fraction, alone or after whole inches, is read if 2, 4, 8, 16, 32 or 64 is
-- below the line and at least 1 and less than that above it. With any other two
-- numbers it is refused, and quoted as I typed it.
-- That holds for the board, the cut and a piece.
p_fractionForm :: Natural -> Natural -> Natural -> Natural -> Say
p_fractionForm w a b k =
  each [a, below + a] (\above ->
    each ["", digits (1 + w) ++ " "] (\front ->
      each (answers (front ++ digits above ++ "/" ++ digits below)) (\(t, answer) ->
        is (unread t answer == not (onTape above below)))))
  where
    below = b * step k
    answers t = [(t, cutPlan t "1/8" []), (t, cutPlan "96" t []), (t, cutPlan (digits (2 + w)) "1/8" [t])]

-- a blank, as in the free line above: every character that Unicode counts as
-- white space, that is, the space, the tab, all line ends and all wide and
-- narrow spaces
blank :: Char -> Bool
blank c = ('\t' <= c && c <= '\r') || ('\8192' <= c && c <= '\8202') || elem c " \133\160\5760\8232\8233\8239\8287\12288"

-- a text without the blanks before and after it, since those are free
bare :: String -> String
bare s = reverse (dropWhile blank (reverse (dropWhile blank s)))

-- whether it contains a character that no length has
strange :: String -> Bool
strange s = not (all (\c -> elem c "0123456789 /") (bare s))

-- a text with this character inserted at this place, and with it instead of the
-- one that was there
withSign :: Int -> String -> Char -> [String]
withSign i t c = [take i t ++ c : drop i t, take i t ++ c : drop (i + 1) t]

-- A text with any character other than the digits 0 to 9, the space and the
-- slash is refused, and quoted as I typed it, as a board, as a cut and as a
-- piece; only blanks before or after the length are free.
-- Tried on any text, and on a good length with a point, a hyphen, a comma
-- or any other character inserted somewhere or typed instead of one of its
-- characters.
p_otherSigns :: Natural -> Natural -> Natural -> Int -> Char -> String -> Say
p_otherSigns w n k i c s =
  each (filter strange (s : concat (map (withSign (i `mod` (1 + length good)) good) (c : ".-,")))) refused
  where
    b = 64 `div` step k
    good = typed b (w * b + 1 + n)

-- a piece longer than this board, typed in whole inches, halves and so on,
-- depending on k: d = 0 gives the shortest such piece
longer :: Natural -> Natural -> Natural -> String
longer board k d = typed (64 `div` step k) (board `div` step k + 1 + d)

-- I am told only the first mistake: the board before the cut, the cut before
-- the pieces, and the pieces in the order in which I typed them, whether one is
-- too long or cannot be read.
-- A piece is too long if it is longer than the board by as little as 1/64, in
-- whole inches or with any fraction, and it is quoted as I typed it, not in
-- lowest terms.
p_firstTrouble :: Natural -> Natural -> Natural -> [Natural] -> Natural -> Natural -> String -> [String] -> Say
p_firstTrouble k cut m ps j d s rest =
  is (cutPlan board (written cut) (good ++ long : "30 1/3" : rest) == Left ("too long: " ++ long))
    /\ is (cutPlan board (written cut) (good ++ "30 1/3" : long : rest) == Left "cannot read: 30 1/3")
    /\ is (cutPlan board "1/3" (long : rest) == Left "cannot read: 1/3")
    /\ is (cutPlan "030" s (long : rest) == Left "cannot read: 030")
  where
    board = written (boardLen k m)
    good = map written (pieceLens k m ps)
    long = longer (boardLen k m) j d

-- a piece for this board: Nothing for one that fits, Just True for one that is
-- too long, Just False for one that cannot be read
piece :: Natural -> (Maybe Bool, (Natural, Natural)) -> String
piece board (Nothing, (_, n)) = written (1 + n `mod` board)
piece board (Just True, (k, n)) = longer board k n
piece _ (Just False, (k, n)) = digits n ++ "/" ++ digits (3 * step k)

-- If several pieces are wrong, I am told about the one that I typed first,
-- whether it is too long or cannot be read, and not about the longest.
-- Pieces that fit may come before it, and any pieces after it: longer and
-- shorter ones that are too long as well, others that cannot be read, and good
-- ones.
p_firstWrongPiece :: Natural -> Natural -> Natural -> [Natural] -> Bool -> (Natural, Natural) -> [(Maybe Bool, (Natural, Natural))] -> Say
p_firstWrongPiece k cut m fitting isLong x others =
  is (cutPlan (written board) (written cut) (map (\n -> piece board (Nothing, (0, n))) fitting ++ first : map (piece board) others)
      == Left ((if isLong then "too long: " else "cannot read: ") ++ first))
  where
    board = boardLen k m
    first = piece board (Just isLong, x)
