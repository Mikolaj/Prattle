-- | What `checkDay` is for: I check the day of a lorry driver before the
-- inspector does. It tells me at which clock time the driver drove on without
-- a due break or beyond the daily limit, and it ends with the totals of the
-- day; a start that is not a proper time is refused.
-- free: what the result is when there are so many minutes that their sum does not fit in an Int
-- free: which classes Kind belongs to
-- free: blanks before and after the start time: such a start may be read as the time without them or refused as a bad start; blanks inside it are refused. Blanks are all characters that Unicode counts as white space (U+0009 to U+000D, U+0020, U+0085, U+00A0, U+1680, U+2000 to U+200A, U+2028, U+2029, U+202F, U+205F, U+3000) and no others, so not U+200B, which has no width
module DriverDayProps where

import DriverDay (Kind (..), checkDay)
import Say

-- ---- writing times

digit :: Int -> String
digit n = take 1 (drop n "0123456789")

-- For 0 to 99.
two :: Int -> String
two n = digit (n `div` 10) ++ digit (n `mod` 10)

number :: Int -> String
number n = if n < 10 then digit n else number (n `div` 10) ++ digit (n `mod` 10)

-- The clock time this many minutes after midnight, or before it when negative.
clock :: Int -> String
clock t = two (m `div` 60) ++ ":" ++ two (m `mod` 60)
  where m = t `mod` 1440

-- A total, with the hours unpadded.
hoursMinutes :: Int -> String
hoursMinutes m = number (m `div` 60) ++ ":" ++ two (m `mod` 60)

proper :: String -> Bool
proper [a, b, ':', c, d] = elem [a, b] (map two [0 .. 23]) && elem [c, d] (map two [0 .. 59])
proper _ = False

-- A blank, as in the free line above: every character that Unicode counts as
-- white space, that is, the space, the tab, all line ends and all wide and
-- narrow spaces.
blank :: Char -> Bool
blank c = ('\t' <= c && c <= '\r') || ('\8192' <= c && c <= '\8202') || elem c " \133\160\5760\8232\8233\8239\8287\12288"

-- A text without the blanks before and after it.
bare :: String -> String
bare s = reverse (dropWhile blank (reverse (dropWhile blank s)))

-- ---- making days

-- A multiple of the step, or one minute less or more; it can also be zero or
-- negative.
near :: Int -> Int -> Int
near step n = step * (k `div` 3) + k `mod` 3 - 1
  where k = n `rem` 45

-- Any entries, their minutes moved close to where the limits are.
entries :: [(Kind, Int)] -> [(Kind, Int)]
entries [] = []
entries ((Driving, n) : es) = (Driving, near 135 n) : entries es
entries ((k, n) : es) = (k, near 15 n) : entries es

-- Work of less than ten hours, driving of up to `most` minutes, or both, but
-- always at least one of them, so that the rests before and after it stay
-- separate.
gap :: Int -> (Int, Int) -> [(Kind, Int)]
gap most (w, d)
  | w `mod` 600 == 0 = [(Driving, 1 + d `mod` most)]
  | otherwise = [(Work, w `mod` 600), (Driving, d `mod` (most + 1))]

-- Rests that are all shorter than `top`, each followed by work, driving or
-- both.
legs :: Int -> [(Int, (Int, Int))] -> [(Kind, Int)]
legs _ [] = []
legs top ((r, g) : xs) = (Rest, top - 1 - r `mod` top) : gap 30 g ++ legs top xs

-- A full break after a minute of driving: one rest, or two with driving between
-- them.
fullBreak :: Bool -> Int -> [(Kind, Int)]
fullBreak oneRest a
  | oneRest = [(Driving, 1), (Rest, 45 + a `mod` 600)]
  | otherwise = [(Driving, 1), (Rest, 15 + a `mod` 15), (Driving, 1), (Rest, 30 + a `mod` 600)]

-- What comes before a moment from which the 270 minutes and the search for a
-- first part start afresh: nothing, for the start of the day, or any entries
-- up to a full break and then a minute of work, so that the next rest is a
-- separate one.
opening :: Maybe (Bool, (Int, [(Kind, Int)])) -> [(Kind, Int)]
opening Nothing = []
opening (Just (oneRest, (a, es))) = entries es ++ fullBreak oneRest a ++ [(Work, 1)]

-- Long drives, each followed by a rest of 40 to 49 minutes: both limits are
-- passed often, and some of the rests are full breaks and some are not.
drives :: [(Int, Int)] -> [(Kind, Int)]
drives [] = []
drives ((d, r) : xs) = (Driving, 100 + 90 * (d `mod` 5)) : (Rest, 40 + r `mod` 10) : drives xs

-- Any entries and then long drives.
busy :: ([(Kind, Int)], [(Int, Int)]) -> [(Kind, Int)]
busy (es, xs) = entries es ++ drives xs

-- An entry of zero or negative minutes, or none.
dropped :: Maybe (Kind, Int) -> [(Kind, Int)]
dropped Nothing = []
dropped (Just (j, n)) = [(j, negate (n `mod` 1000))]

-- An entry split into pieces of the same kind that add up to it. There is one
-- piece more than the list is long, and after each piece but the last there may
-- be an entry that is to be dropped. An entry of zero or fewer minutes stays as
-- it is.
inPieces :: Kind -> Int -> [(Int, Maybe (Kind, Int))] -> [(Kind, Int)]
inPieces k m ((a, between) : cs) | m > 0 = (k, a `mod` m) : dropped between ++ inPieces k (m - a `mod` m) cs
inPieces k m _ = [(k, m)]

-- Each entry in pieces, with one list for each entry; entries without a list
-- are not split.
cut :: [(Kind, Int)] -> [[(Int, Maybe (Kind, Int))]] -> [(Kind, Int)]
cut ((k, m) : es) (cs : css) = inPieces k m cs ++ cut es css
cut es _ = es

-- ---- adding up days and taking answers apart

same :: Kind -> Kind -> Bool
same Driving Driving = True
same Work Work = True
same Rest Rest = True
same _ _ = False

spent :: Kind -> [(Kind, Int)] -> Int
spent _ [] = 0
spent k ((j, m) : es) = (if same k j && m > 0 then m else 0) + spent k es

total :: [(Kind, Int)] -> Int
total es = spent Driving es + spent Work es + spent Rest es

-- The line with the totals of a day that starts this many minutes after
-- midnight.
totals :: Int -> [(Kind, Int)] -> String
totals start es = "driving " ++ hoursMinutes (spent Driving es) ++ ", other work " ++ hoursMinutes (spent Work es) ++ ", rest " ++ hoursMinutes (spent Rest es) ++ ", end " ++ clock (start + total es)

-- The last line, if there is one.
ending :: [String] -> [String]
ending [] = []
ending [l] = [l]
ending (_ : ls) = ending ls

-- All lines but the last.
warnings :: [String] -> [String]
warnings [] = []
warnings [_] = []
warnings (l : ls) = l : warnings ls

-- The lines that have this text after the time.
about :: String -> [String] -> [String]
about _ [] = []
about text (l : ls) = if drop 5 l == text then l : about text ls else about text ls

-- The lines about breaks for a day that starts this many minutes after
-- midnight.
overdue :: Int -> [(Kind, Int)] -> [String]
overdue start es = about " break overdue" (checkDay (clock start) es)

-- ---- the properties

-- The last line has the totals of the three kinds, entries of zero or fewer
-- minutes left out, and the clock time at which the day ends, also when that is
-- after midnight.
p_lastLine :: Int -> [(Kind, Int)] -> Say
p_lastLine s es = is (ending (checkDay (clock start) (entries es)) == [totals start (entries es)])
  where start = s `mod` 1440

-- Before the last line there are only lines with a proper clock time and one of
-- the two texts.
p_onlyTheseLines :: Int -> [(Kind, Int)] -> Say
p_onlyTheseLines s es = each (warnings (checkDay (clock s) (entries es))) (\l -> is (proper (take 5 l) && elem (drop 5 l) [" break overdue", " day limit"]))

-- Neighbouring entries of one kind, whatever kind it is, count as one entry
-- with the sum of their minutes: if entries are written in any number of
-- pieces, side by side or with entries of zero or negative minutes of any kind
-- between them, the answer stays the same.
p_piecesAreOneEntry :: Int -> ([(Kind, Int)], [(Int, Int)]) -> [[(Int, Maybe (Kind, Int))]] -> Say
p_piecesAreOneEntry s day css = is (checkDay (clock s) (cut (busy day) css) == checkDay (clock s) (busy day))

-- A rest in pieces, side by side or with entries of zero or negative minutes
-- between them, is one rest of all their minutes. After 270 minutes of driving,
-- pieces that add up to 45 minutes are a full break, for example 20 and 25, and
-- pieces that add up to 44 are not.
-- If the pieces of an earlier rest add up to 15 to 44 minutes, 30 in pieces are
-- enough, and 29 are not; if they add up to less, 45 are still needed.
p_restInPieces :: Int -> Int -> [(Int, Maybe (Kind, Int))] -> Int -> [(Int, Maybe (Kind, Int))] -> Say
p_restInPieces s f cs t ds = is (overdue start day == (if later < enough then [clock (start + 270 + early + later) ++ " break overdue"] else []))
  where
    start = s `mod` 1440
    early = (15 + f `mod` 45) `mod` 45
    enough = if early >= 15 then 30 else 45
    later = 1 + (enough - 1 + t `mod` 90) `mod` 90
    day = (Driving, 1) : inPieces Rest early cs ++ (Driving, 269) : inPieces Rest later ds ++ [(Driving, 1)]

-- From the start of the day or from any full break on, as long as there is
-- no other full break (first rests under 15, then one under 45, then only
-- rests under 30, with any work, driving or both between them), 270 minutes of
-- driving give no line about a break.
-- The next minute of driving gives one, with the time at which that minute
-- starts. The line is not repeated, however long the driver goes on like that.
p_breakOverdue :: Int -> Maybe (Bool, (Int, [(Kind, Int)])) -> [(Int, (Int, Int))] -> (Int, (Int, Int)) -> [(Int, (Int, Int))] -> Int -> Int -> Say
p_breakOverdue s o xs y zs w e = is (driven <= 270) ==> is (overdue start allowed == earlier) /\ is (overdue start (allowed ++ more) == earlier ++ [clock (start + total allowed) ++ " break overdue"])
  where
    start = s `mod` 1440
    before = opening o
    earlier = if null before then [] else overdue start before
    quiet = legs 15 xs ++ legs 45 [y] ++ legs 30 zs
    driven = spent Driving quiet
    allowed = before ++ quiet ++ [(Driving, 270 - driven), (Work, w `mod` 60)]
    more = (Driving, 1 + 100 * (e `mod` 7)) : legs 30 zs

-- The first rest of 15 to 44 minutes since the start of the day or the last
-- full break, and the next rest of 30 minutes or more, make a full break,
-- whatever driving, work and rests under 30 are between them and whatever came
-- before.
-- After it, 270 minutes of driving and one more rest under 45 give no line
-- about a break, and the next minute of driving gives one.
p_dividedBreak :: Int -> Maybe (Bool, (Int, [(Kind, Int)])) -> [(Int, (Int, Int))] -> (Int, (Int, Int)) -> [(Int, (Int, Int))] -> Int -> Int -> Say
p_dividedBreak s o xs (r, g) zs a q = is (overdue start (before ++ [(Driving, 270), (Rest, short), (Driving, 1)]) == overdue start before ++ [clock (start + total before + 270 + short) ++ " break overdue"])
  where
    start = s `mod` 1440
    before = opening o ++ legs 15 xs ++ (Rest, 44 - r `mod` 30) : gap 300 g ++ legs 30 zs ++ [(Rest, 30 + a `mod` 600)]
    short = 44 - q `mod` 45

-- After a full break, in one rest or in two, the lines about breaks are those
-- of a new day that starts at that moment: neither the driving nor a rest from
-- before the end of the break counts any more.
p_afreshAfterFullBreak :: Int -> [(Kind, Int)] -> Bool -> Int -> Int -> [(Kind, Int)] -> Say
p_afreshAfterFullBreak s es oneRest a b more = is (overdue start (before ++ after) == overdue start before ++ overdue (start + total before) after)
  where
    start = s `mod` 1440
    before = entries es ++ fullBreak oneRest a
    after = [(Driving, 270), (Rest, 44 - b `mod` 45), (Driving, 1)] ++ entries more

-- 540 minutes of driving in a day give no line about the day, whatever the
-- breaks; the next minute of driving gives one with the time at which it
-- starts, and there is no second one.
p_dayLimit :: Int -> [(Kind, Int)] -> Int -> Int -> [(Kind, Int)] -> Say
p_dayLimit s es w e more = is (driven <= 540) ==> is (about text (checkDay (clock start) allowed) == []) /\ is (about text (checkDay (clock start) (allowed ++ (Driving, 1 + 100 * (e `mod` 7)) : entries more)) == [clock (start + total allowed) ++ text])
  where
    text = " day limit"
    start = s `mod` 1440
    driven = spent Driving (entries es)
    allowed = entries es ++ [(Driving, 540 - driven), (Work, w `mod` 60)]

-- The two kinds of lines are in order of time, also across midnight, and at the
-- same moment the break comes first. The day here is made so that the break
-- is overdue at the time t and the day limit is passed somewhat before, at or
-- after it.
p_linesByTime :: Int -> Int -> Int -> Say
p_linesByTime t x y = is (warnings (checkDay (clock (breakAt - a - b - 360)) made) == (if dayAt < breakAt then [dayLine, breakLine] else [breakLine, dayLine]))
  where
    a = 270 - x `mod` 271
    b = y `mod` 271
    breakAt = t `mod` 1440
    dayAt = breakAt + 270 - a - b
    made = [(Driving, a), (Rest, 45), (Driving, b), (Rest, 45), (Driving, 541)]
    breakLine = clock breakAt ++ " break overdue"
    dayLine = clock dayAt ++ " day limit"

-- What comes later in the day only adds lines after the existing ones: up to
-- any moment, also in the middle of a drive, the lines are the first lines of
-- the longer day.
-- So all lines but the last are in order of time, and a day limit passed
-- between two overdue breaks is between their lines.
p_laterLinesBehind :: Int -> ([(Kind, Int)], [(Int, Int)]) -> Int -> Int -> ([(Kind, Int)], [(Int, Int)]) -> Say
p_laterLinesBehind s early n m late = is (take (length known) (warnings (checkDay (clock s) (first ++ more))) == known)
  where
    first = busy early ++ [(Driving, 45 * (n `mod` 12))]
    more = (Driving, 45 * (m `mod` 12)) : busy late
    known = warnings (checkDay (clock s) first)

-- However long a rest is, the day goes on after it. If a rest of 45 minutes
-- anywhere in the day is made longer by any time, the lines from before it stay
-- as they are, and the times in the lines from after it move by exactly that
-- time.
-- No line appears or disappears, for the breaks or for the day limit, and the
-- totals are those of all entries before and after it.
p_longRest :: Int -> ([(Kind, Int)], [(Int, Int)]) -> Int -> Int -> ([(Kind, Int)], [(Int, Int)]) -> Say
p_longRest s early x y late = is (answer start (45 + longer) == take n (warnings (answer start 45)) ++ drop n (warnings (answer (start + longer) 45)) ++ [totals start (day (45 + longer))])
  where
    start = s `mod` 1440
    longer = 300 * (x `mod` 1000) + y `mod` 300
    day r = busy early ++ (Rest, r) : busy late
    answer t r = checkDay (clock t) (day r)
    n = length (warnings (checkDay (clock start) (busy early)))

-- The answer is only "bad start" exactly when the start is not two digits from
-- 00 to 23, a colon and two digits from 00 to 59. The one case that I leave
-- open, since I did not say, is such a time with blanks before or after it: it
-- may be refused, or give the answer for the time without them.
-- Tried on the empty text and on any other, on hours and minutes around those
-- limits, and on such a time with blanks or any text around it, cut off at
-- either end or with one character changed, left out or replaced by a longer
-- text.
p_badStart :: Int -> Int -> Int -> String -> [(Kind, Int)] -> Say
p_badStart h m i by es = each (["", by, text, take place text, drop place text, by ++ text, " " ++ text, text ++ " ", "\t " ++ text ++ "\n"] ++ map changed (by : ["0", " ", "-", "+", ".", ":", "x"])) (\t -> is (fine t (checkDay t (entries es))))
  where
    text = two ((h + 20) `mod` 100) ++ ":" ++ two ((m + 55) `mod` 100)
    place = i `mod` 6
    changed new = take place text ++ new ++ drop (place + 1) text
    fine t answer
      | proper t = answer /= ["bad start"]
      | otherwise = answer == ["bad start"] || (proper (bare t) && answer == checkDay (bare t) (entries es))
